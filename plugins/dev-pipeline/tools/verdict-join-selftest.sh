#!/usr/bin/env bash
# shellcheck disable=SC2016  # expected lines hold literal backticks
# verdict-join-selftest.sh — behavioral selftest for tools/verdict-join.sh, under --format report (the join review-lead's
# report goes through) and --format verdict. The lane-verdict format is also driven through run.sh in
# skills/run/run-joined-selftest.sh.
#
# INVARIANTS GUARDED: a plain finding the lane session judged in a `- dropped:` or `- decided:` line, named there as
# `blind <id>`, is not added, wins over every pairing, is still counted, and its fate says which; a judged line's site
# alone, a `pass-1 <id>` or a quoted Notes line leaves out nothing. A review-lead report in the lane grammar is joined by the verdict rules: a
# plain blocker within 3 lines of a lane blocker tags it [lane+blind] and keeps its text under it, one within 3 lines of a lane note tags that note
# [blind: blocker] (after its dimension tag in a report), keeps its text under it and counts as rated differently; any other plain blocker or
# note is added as [blind] with the next free id and flips an approve, as a merged plain blocker does; a plain note near a lane finding other than a dismissal is not listed
# again; an added note keeps within the checker's four-line limit. Both formats end with one visible
# `lane vs blind:` line and the hidden v6 machine line, and write no fold, pair list, session line or blind draft; the
# machine line holds the v6 keys alone, per-session usage, the --telemetry facts and what the join computes from them,
# and one text-free row per finding in pairing order, each blind row with its fate. With no plain draft
# the verdict stands, its Notes say why, and the line says the blind review did not return. An added finding drops the
# lane's `None open. <n> resolved` line as it drops `None.`. With a changed-line set
# (a later review), a plain finding sited outside it is left out and counted; one inside it, or with no site, is added;
# an unreadable set is exit 2. With --demoted, a later-round note takes out each blind finding in a markdown file that it
# names, and is printed without the ids; a named finding in any other file, or a join without the flag, adds the finding.
# A pass-1 finding that the lane draft neither marks on an open finding nor names on a
# dropped, decided or later-round line is added back as a lane finding, on an unchanged line too, before the blind join.
# --format verdict refuses to join without a readable pass-1 draft.
# An outsider blocker goes first in both formats until a code quote or the operator's own row ends it; in a report with
# no record, a sentence of the ticket ends it too. A verdict then has the critical risk line, a report the Summary line.
#
# Operator-safe: no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/verdict-join.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/verdict-join-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT
# --format verdict needs a pass-1 draft. A case that is not about pass 1 goes through $TOOL, which hands the join a clean
# one; the pass-1 cases call $JOIN
JOIN="$TOOL"; TOOL="$T/join.sh"; P1NONE="$T/pass1-none.md"
printf '%s\n' 'verdict: approve' '## Findings' 'None.' > "$P1NONE"
printf '%s\n' '#!/usr/bin/env bash' 'case " $* " in *" --format report "*) exec bash "'"$JOIN"'" "$@" ;; esac' \
  'exec bash "'"$JOIN"'" "$@" --pass1 "'"$P1NONE"'"' > "$TOOL"

SHA=0123456789abcdef0123456789abcdef01234567
BY='reviewed-by: second-shift review-lead (v1)'
# lead <verdict> <summary lines...> -- <findings lines...>: a review-lead report in the lane grammar
lead() {
  local v="$1"; shift; printf '%s\n' "verdict: $v" "reviewed: $SHA" "$BY" '' '## Summary' ''
  while [ "$1" != -- ]; do printf '%s\n' "$1"; shift; done; shift
  printf '%s\n' '' '## Findings' ''; printf '%s\n' "$@"
}
lead needs-work 'Not mergeable yet.' 'Fix B1 and N1.' -- '- [blocker] B1 [Security] src/a.ts:10 — injection' '  Scenario: a quote → the query breaks' \
  '- [note] N1 [Performance] src/b.ts:5 — slow' > "$T/lead.md"
lead approve 'Mergeable as it is.' 'Nothing to do.' -- 'None.' > "$T/lead-clean.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:12 — the same injection' '  Scenario: x → y' \
  '- [blocker] B2 src/c.ts:3 — off by one' '  Scenario: n = 0 → crash' '- [note] N1 src/d.ts:1 — style' > "$T/plain.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:11 — the same injection' > "$T/plain-agrees.md"
devjs() { printf '%s\n' "$1" | sed -n 's/^<!-- plain-vs-lane: \(.*\) -->$/\1/p'; }
above() { printf '%s\n' "$1" | sed '/^lane vs blind: /,$d'; }
findings() { printf '%s\n' "$1" | awk '/^## Findings/ { on = 1; next } /^## / { on = 0 } on'; }

OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain.md" --format report)"; RC=$?
F="$(findings "$OUT")"
[ "$RC" -eq 0 ] && grep -qxF -- '- [blocker] B1 [lane+blind] [Security] src/a.ts:10 — injection' <<<"$F" \
  && ok "(r1) a plain blocker 2 lines from a report's blocker merges into it as [lane+blind]" || bad "(r1) rc=$RC: $F"
grep -qxF -- '- [blocker] B2 [blind] src/c.ts:3 — off by one' <<<"$F" && grep -qxF '  Scenario: n = 0 → crash' <<<"$F" \
  && [ "$(grep -c '^- \[blocker\]' <<<"$F")" -eq 2 ] \
  && ok "(r2) a plain-only blocker is added to the report as [blind] with the next B id and its continuation" || bad "(r2) $F"
grep -qxF -- '- [note] N2 [blind] src/d.ts:1 — style' <<<"$F" \
  && ok "(r3) a plain-only note is added to the report as [blind] with the next N id" || bad "(r3) $F"
[ "$(sed -n 1,3p <<<"$OUT")" = "$(sed -n 1,3p "$T/lead.md")" ] \
  && ok "(r9b) the verdict, reviewed and reviewed-by lines pass through the join unchanged" || bad "(r9b) $(sed -n 1,3p <<<"$OUT")"

# both formats: one visible line, then the hidden machine line, last
printf '%s\n' 'verdict: needs-work' "reviewed: $SHA" '' '## Findings' '' '- [blocker] B1 src/a.ts:10 — injection' '- [note] N1 src/b.ts:5 — slow' > "$T/lane-n.md"
for f in report verdict; do
  src="$T/lead.md"; [ "$f" = verdict ] && src="$T/lane-n.md"
  OUT="$(bash "$TOOL" "$src" "$T/plain.md" --format "$f")"
  [ "$(grep -c '^lane vs blind: ' <<<"$OUT")" -eq 1 ] \
    && grep -qxF 'lane vs blind: 1 agreed, 0 rated differently, 1 lane alone, 2 blind alone' <<<"$OUT" \
    && [ "$(tail -n 2 <<<"$OUT" | head -n 1)" = 'lane vs blind: 1 agreed, 0 rated differently, 1 lane alone, 2 blind alone' ] \
    && [[ "$(tail -n 1 <<<"$OUT")" == '<!-- plain-vs-lane: {'*'} -->' ]] && jq -e --arg f "$f" '.tool == $f' <<<"$(devjs "$OUT")" >/dev/null \
    && ! grep -qE '<details|</details>|dev: lane vs blind|Lane session:|Blind session:|blind review, as written|^- Verdict:|^- Ready to merge:|^\*\*[a-z].*\*\* \([0-9]+\)$' <<<"$OUT" \
    && [ "$(awk '/^## Notes/ { on = 1 } on && /^lane vs blind: /' <<<"$OUT")" != "" ] \
    && ok "(r4) --format $f writes one 'lane vs blind:' line under ## Notes and the hidden JSON line last, and no fold, pair list, session line or blind draft" \
    || bad "(r4) --format $f: $(tail -n 6 <<<"$OUT" | tr '\n' '|')"
done
lead needs-work 'Not mergeable yet.' 'Fix every finding.' -- '- [blocker] B1 [Test Coverage] src/a.ts:1 — untested' '- [note] N1 [Design fidelity] src/b.ts:2 — off-grid' \
  '- [note] N2 [Orders] src/c.ts:3 — a repo tag' '- [note] N3 src/d.ts:4 — no tag' '- [note] N4 src/z.ts:40 — Dismissed. not reachable' > "$T/lead-dims.md"
OUT="$(bash "$TOOL" "$T/lead-dims.md" '' --format report --why 'the blind review ran past 3600s')"
grep -qxF 'Joined review: the blind review ran past 3600s, so this report is review-lead alone.' <<<"$OUT" \
  && grep -qxF 'lane vs blind: the blind review did not return' <<<"$OUT" && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] \
  && jq -e '.vd == {"lead": "needs-work", "blind": null} and .lead == null and .blind == null and ([.f[] | .src] | unique) == ["lead"]' <<<"$(devjs "$OUT")" >/dev/null \
  && ! grep -q '<details' <<<"$OUT" \
  && ok "(r9) with no plain draft the report stands, its Notes say why, the line says the blind review did not return, and the blind verdict and an unmeasured session are null" \
  || bad "(r9) $(tail -n 5 <<<"$OUT" | tr '\n' '|')"
WANT='[["B1","b",1,null,"test-coverage"],["N1","n",2,null,"design-fidelity"],["N2","n",3,null,"other"],["N3","n",4,null,null],["N4","d",40,null,null]]'
[ "$(jq -c '[.f[] | [.id, .class, .line, .pair, .category]]' <<<"$(devjs "$OUT")")" = "$WANT" ] \
  && ok "(r25) with no blind draft every lane finding has a row in draft order; a dimension is lowercase with hyphens, a repo's own tag is other, no tag is null" || bad "(r25) $(devjs "$OUT")"
OUT="$(bash "$TOOL" "$T/lane-n.md" '')"
grep -qxF 'Joined review: the blind review did not return, so this verdict is the lane review alone.' <<<"$OUT" \
  && [ "$(grep -c '^lane vs blind: the blind review did not return$' <<<"$OUT")" -eq 1 ] && [[ "$(tail -n 1 <<<"$OUT")" == '<!-- plain-vs-lane: '* ]] \
  && ok "(r9) under --format verdict too, a missing blind review gives the one line and the machine line" || bad "(r9) verdict: $(tail -n 5 <<<"$OUT" | tr '\n' '|')"

lead approve 'Mergeable as it is.' 'Nothing to do.' -- 'None.' > "$T/lead-approve.md"
OUT="$(bash "$TOOL" "$T/lead-approve.md" "$T/plain.md" --format report)"; printf '%s\n' "$OUT" > "$T/joined-flip.md"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-flip.md")"; RC=$?
[ "$RC" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qx 'Not mergeable yet.' <<<"$OUT" && grep -qx 'Fix the \[blind\] findings in Findings.' <<<"$OUT" \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 3 blind alone; blind flipped the verdict' <<<"$OUT" \
  && jq -e '.vd == {"lead": "approve", "blind": "needs-work"} and ([.f[] | select(.src == "blind") | .fate] == ["B1", "B2", "N1"])' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(r6) a blind finding flips a report's approve; the line says so, and the joined report passes verdict-check.sh with no record" \
  || bad "(r6) rc=$RC check=$CHECK $(above "$OUT" | tr '\n' '|')"

OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain-agrees.md" --format report)"
! grep -q '\[blind\]' <<<"$OUT" && grep -qxF -- '- [blocker] B1 [lane+blind] [Security] src/a.ts:10 — injection' <<<"$OUT" \
  && ok "(r7) a plain blocker that agrees adds nothing" || bad "(r7) $OUT"

bash "$TOOL" "$T/lead.md" "$T/plain.md" --format bogus >/dev/null 2>&1; RC=$?
[ "$RC" -eq 2 ] && ok "(r10) an unknown --format is usage: exit 2" || bad "(r10) rc=$RC"
bash "$TOOL" "$T/lead.md" "$T/plain.md" --other-comments "$T/plain.md" >/dev/null 2>&1; RC=$?
[ "$RC" -eq 2 ] && ok "(r27) an unknown flag is usage: exit 2" || bad "(r27) rc=$RC"

lead needs-work 'Not mergeable yet.' 'Fix B1.' -- '- [blocker] B1 [Pipeline] Makefile:12 — the test target never runs' > "$T/lead-make.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B4 Makefile:13 — test target skipped' '- [blocker] B5 build/Dockerfile:2 — wrong base' > "$T/plain-make.md"
OUT="$(bash "$TOOL" "$T/lead-make.md" "$T/plain-make.md" --format report)"
grep -qxF -- '- [blocker] B1 [lane+blind] [Pipeline] Makefile:12 — the test target never runs' <<<"$OUT" \
  && grep -qxF -- '- [blocker] B2 [blind] build/Dockerfile:2 — wrong base' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | [.id, .fate]] == [["B5", "B2"], ["B4", "paired"]]' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(r12) an extensionless path (Makefile:12) is a finding's site: plain's Makefile:13 agrees with it" || bad "(r12) $OUT"

printf '%s\n' 'verdict: approve' '## Findings' '- [note] N1 src/b.ts:6 — slow loop' > "$T/plain-note.md"
OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain-note.md" --format report)"
! grep -q '\[blind\]' <<<"$OUT" && jq -e '[.f[] | select(.src == "blind") | [.class, .fate, .distance]] == [["n", "paired", 1]]' <<<"$(devjs "$OUT")" >/dev/null \
  && grep -qxF 'lane vs blind: 1 agreed, 0 rated differently, 1 lane alone, 0 blind alone' <<<"$OUT" \
  && ok "(r13) a plain note at a lane note's site is an agreed note and is not listed again" || bad "(r13) $(devjs "$OUT")"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/b.ts:5 — the loop is quadratic' > "$T/plain-on-note.md"
sed 's/— slow$/— slow, as the plain review also says/' "$T/lead.md" > "$T/lead-cites.md"
OUT="$(bash "$TOOL" "$T/lead-cites.md" "$T/plain-on-note.md" --format report)"
[ "$(findings "$OUT" | grep -c '^- \[')" -eq 2 ] \
  && [ "$(findings "$OUT" | grep -A1 -F -- '- [note] N1 ')" = "$(printf '%s\n' '- [note] N1 [Performance] [blind: blocker] src/b.ts:5 — slow, as the plain review also says' '  blind B1: src/b.ts:5 — the loop is quadratic')" ] \
  && jq -e '[.f[] | [.src, .class, .category, .pair, .fate]] == [["lead", "n", "performance", 1, null], ["blind", "b", null, 1, "paired"], ["lead", "b", "security", null, null]]' <<<"$(devjs "$OUT")" >/dev/null \
  && grep -qxF 'lane vs blind: 0 agreed, 1 rated differently, 1 lane alone, 0 blind alone' <<<"$OUT" \
  && ok "(r14) a plain blocker at a lane note's site tags that note [blind: blocker] after its dimension, keeps its text under it and is not listed again; the line counts it as rated differently" || bad "(r14) $(devjs "$OUT") $(findings "$OUT" | tr '\n' '|')"
OUT="$(bash "$TOOL" "$T/lane-n.md" "$T/plain-on-note.md")"; printf '%s\n' "$OUT" > "$T/joined-tag.md"
grep -qxF -- '- [note] N1 [blind: blocker] src/b.ts:5 — slow' <<<"$OUT" && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF '  blind B1: src/b.ts:5 — the loop is quadratic' <<<"$OUT" \
  && ok "(r14) under --format verdict the tag follows the note's id" || bad "(r14) verdict: $(findings "$OUT" | tr '\n' '|')"

{ printf '%s\n' 'verdict: approve' '## Extra' '## Findings'; printf -- '- [note] N1 src/z.ts:30 — a | pipe and </details> and --> and Ready to merge? then %s\n' "$(printf 'word %.0s' $(seq 60))"; } > "$T/plain-hostile.md"
OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain-hostile.md" --format report)"
grep -q '^- \[note\] N2 \[blind\] src/z.ts:30 — a | pipe and </details> and --> and Ready to merge then word' <<<"$OUT" && ! grep -q 'Ready to merge?' <<<"$OUT" \
  && [ "$(grep -c '^<!-- plain-vs-lane: ' <<<"$OUT")" -eq 1 ] && [[ "$(tail -n 1 <<<"$OUT")" == '<!-- plain-vs-lane: '*' -->' ]] \
  && jq -e '.f | length == 3' <<<"$(devjs "$OUT")" >/dev/null && ! grep -q '^## Extra' <<<"$OUT" \
  && ok "(r17) plain text cannot break the body: Ready to merge? loses its question mark, plain's own sections stay out, and the machine line stays one line" || bad "(r17) $(tail -n 4 <<<"$OUT" | tr '\n' '|')"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:9 — injection' '- [blocker] B2 src/a.ts:11 — injection again' > "$T/plain-two.md"
OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain-two.md" --format report)"
! grep -q '\[blind\]' <<<"$OUT" && jq -e '[.f[] | select(.src == "blind") | [.id, .fate, .pair, .distance]] == [["B1", "paired", 1, 1], ["B2", "absorbed", 1, 1]]' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(r19) two plain blockers at one lane blocker are one agreed pair: the first is paired, the second absorbed, each with its distance" || bad "(r19) $(devjs "$OUT")"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:10 — injection' '- [note] N1 src/a.ts:11 — the quote is not escaped' \
  '- [note] N2 src/b.ts:5 — slow' '- [note] N3 src/b.ts:7 — slow again' > "$T/plain-taken.md"
OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain-taken.md" --format report)"
jq -e '[.f[] | select(.src == "blind") | [.id, .fate, .pair, .distance]] == [["B1", "paired", 1, 0], ["N2", "paired", 2, 0], ["N1", "paired", 1, 1], ["N3", "paired", 2, 2]]' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(r19b) a blind note paired with a lane finding another blind finding took carries that finding's pair and its distance" || bad "(r19b) $(devjs "$OUT" | jq -c .f)"

V6KEYS='["base","blind","blind_status","ctx","cut","f","h","head","lead","m","mode","rel","self","t0","tj","tool","tr","v","vd"]'
v6ok() { jq -e --argjson k "$V6KEYS" '.v == 6 and keys == $k and (.f | type) == "array" and (.f | all(keys == ["category","class","distance","fate","id","line","pair","path","src"]))' <<<"$1" >/dev/null 2>&1; }
printf '%s\n' 'verdict: needs-work' 'reviewed: abc' '' '## Findings' '' '- [blocker] B1 src/a.ts:10 — injection' '  Scenario: a quote → the query breaks' \
  '- [note] N1 src/b.ts:5 — slow' '- [note] N2 src/z.ts:40 — Dismissed. not reachable' > "$T/lane-v.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:9 — injection' '- [blocker] B2 src/a.ts:11 — injection again' \
  '- [blocker] B3 src/c.ts:3 — off by one' '- [note] the docs are stale' '- [note] N0 src/k.ts:1 — ticket-unavailable — getJiraIssue could not fetch GH-42' > "$T/plain-v.md"

# ---- --telemetry: the caller's facts, what the join computes from them, and the rows ----
G="$T/repo"; mkdir -p "$G"; git -C "$G" init -q; git -C "$G" config user.email t@example.invalid; git -C "$G" config user.name t
git -C "$G" config commit.gpgsign false
printf '%s\n' one two > "$G/a.txt"; git -C "$G" add -A; git -C "$G" commit -qm base; GB="$(git -C "$G" rev-parse HEAD)"
printf '%s\n' one three four five > "$G/a.txt"; printf '%s\n' x y z > "$G/b.txt"; git -C "$G" add -A; git -C "$G" commit -qm head; GH="$(git -C "$G" rev-parse HEAD)"
printf '%s\n' 'the skill prompt' > "$T/p1.md"; printf '%s\n' 'the plain prompt' > "$T/p2.md"
WANTH="$(cat "$T/p1.md" "$T/p2.md" | { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi; } | cut -d' ' -f1)"
# The result of `claude -p --output-format json`: total_cost_usd, num_turns, usage with the four token kinds, and
# modelUsage keyed by model id with each model's costUSD. Source: the Agent SDK's SDKResultMessage type,
# https://docs.claude.com/en/docs/agent-sdk/typescript.
jq -n '{type:"result",subtype:"success",result:"verdict: approve",total_cost_usd:0.42,num_turns:7,
  usage:{input_tokens:10,output_tokens:20,cache_read_input_tokens:30,cache_creation_input_tokens:40},
  modelUsage:{"claude-haiku-5-5":{costUSD:0.01,inputTokens:5},"claude-sonnet-5-5":{costUSD:0.41,inputTokens:9}}}' > "$T/blind.json"
jq -n --arg h "$GH" --arg b "$GB" --arg w "$G" --arg be "$T/blind.json" --arg p1 "$T/p1.md" --arg p2 "$T/p2.md" \
  '{head:$h, base:$b, worktree:$w, t0:1700000000, tr:1700000300, mode:"interactive", lead_model:"claude-opus-5-5", ticket_source:"github",
    record:true, blind_envelope:$be, lead_envelope:null, rel_review_toolkit:"9.1.0", prompts:[$p1, $p2], blind_status:"ok",
    self:["lead_model","ticket_source","record","mode"]}' > "$T/tel.json"
B4="$(date +%s)"
OUT="$(bash "$TOOL" "$T/lead.md" "$T/plain.md" --format report --telemetry "$T/tel.json" --lane-cost 1.2 --lane-wall 100 --plain-cost 9 --plain-wall 55)"; RC=$?; AF="$(date +%s)"
RR="$(devjs "$OUT")"; RELD="$(jq -r .version "$HERE/../.claude-plugin/plugin.json")"
[ "$RC" -eq 0 ] && v6ok "$RR" \
  && jq -e --arg h "$GH" --arg b "$GB" --arg hh "$WANTH" --arg rd "$RELD" --argjson b4 "$B4" --argjson af "$AF" '.head == $h and .base == $b and .t0 == 1700000000 and .tr == 1700000300
    and .mode == "interactive" and .ctx == {ticket_source: "github", record: true, files: 2, added: 6, deleted: 1}
    and .rel == {dev_pipeline: $rd, review_toolkit: "9.1.0"} and .h == $hh and .tj >= $b4 and .tj <= $af and .vd == {lead: "needs-work", blind: "needs-work"}
    and .m == {lead: "claude-opus-5-5", blind: "claude-sonnet-5-5"} and .blind_status == "ok" and .self == ["lead_model","ticket_source","record","mode"]' <<<"$RR" >/dev/null \
  && ok "(r43) --telemetry: its keys alone reach the line, ctx counts git diff --numstat base...head, rel reads both releases, h hashes the prompt files, tj is the join's time, m names the blind model from its envelope, and vd holds both verdicts" \
  || bad "(r43) rc=$RC json=$RR"
[ "$(jq -c '[.blind, .lead]' <<<"$RR")" = '[{"usd":0.42,"in":10,"out":20,"cr":30,"cw":40,"turns":7,"s":55},{"usd":1.2,"in":null,"out":null,"cr":null,"cw":null,"turns":null,"s":100}]' ] \
  && ok "(r44) the blind usage comes from its envelope and a --plain-cost beside it is not used; the lead with no envelope takes usd and s from the flags, and its token kinds and turns are null" \
  || bad "(r44) usage=$(jq -c '[.blind, .lead]' <<<"$RR")"
WANT='[{"src":"blind","id":"B2","class":"b","category":null,"path":"src/c.ts","line":3,"pair":null,"distance":null,"fate":"B2"},{"src":"lead","id":"B1","class":"b","category":"security","path":"src/a.ts","line":10,"pair":1,"distance":2,"fate":null},{"src":"blind","id":"B1","class":"b","category":null,"path":"src/a.ts","line":12,"pair":1,"distance":2,"fate":"paired"},{"src":"lead","id":"N1","class":"n","category":"performance","path":"src/b.ts","line":5,"pair":null,"distance":null,"fate":null},{"src":"blind","id":"N1","class":"n","category":null,"path":"src/d.ts","line":1,"pair":null,"distance":null,"fate":"N2"}]'
[ "$(jq -c .f <<<"$RR")" = "$WANT" ] \
  && ok "(r24) under --format report a lead row keeps its id and its dimension as the category, and each added blind finding's fate is its new id" || bad "(r24) f=$(jq -c .f <<<"$RR")"

jq -n '{total_cost_usd:1.5,num_turns:5,usage:{input_tokens:1,output_tokens:2,cache_read_input_tokens:3,cache_creation_input_tokens:4},
  modelUsage:{"claude-opus-5-5":{costUSD:1.5,inputTokens:1}}}' > "$T/lead-env.json"
jq -n --arg le "$T/lead-env.json" '{mode:"headless", lead_model:"self-said", lead_envelope:$le, self:[]}' > "$T/tel-lane.json"
OUT="$(bash "$TOOL" "$T/lane-v.md" "$T/plain-v.md" --telemetry "$T/tel-lane.json" --ticket true --lane-cost 9 --lane-wall 100 --plain-cost 0.3 --plain-wall '')"; RJ="$(devjs "$OUT")"
v6ok "$RJ" && jq -e '.lead == {usd: 1.5, in: 1, out: 2, cr: 3, cw: 4, turns: 5, s: 100} and .m.lead == "claude-opus-5-5" and .mode == "headless" and .self == []
    and .blind.usd == 0.3 and .blind.s == null' <<<"$RJ" >/dev/null \
  && ok "(r45) a lead envelope gives the lead's model and usage, ahead of a self-reported model and a --lane-cost; an empty --plain-wall is null, never 0; --ticket writes no key" || bad "(r45) json=$RJ"
WANT='[{"src":"blind","id":"B3","class":"b","category":null,"path":"src/c.ts","line":3,"pair":null,"distance":null,"fate":"B2"},{"src":"lead","id":"B1","class":"b","category":null,"path":"src/a.ts","line":10,"pair":1,"distance":1,"fate":null},{"src":"blind","id":"B1","class":"b","category":null,"path":"src/a.ts","line":9,"pair":1,"distance":1,"fate":"paired"},{"src":"blind","id":"B2","class":"b","category":null,"path":"src/a.ts","line":11,"pair":1,"distance":1,"fate":"absorbed"},{"src":"lead","id":"N1","class":"n","category":null,"path":"src/b.ts","line":5,"pair":null,"distance":null,"fate":null},{"src":"blind","id":null,"class":"n","category":null,"path":null,"line":null,"pair":null,"distance":null,"fate":"N3"},{"src":"lead","id":"N2","class":"d","category":null,"path":"src/z.ts","line":40,"pair":null,"distance":null,"fate":null}]'
[ "$(jq -c .f <<<"$RJ")" = "$WANT" ] && [ "$(jq .cut <<<"$RJ")" = 0 ] && grep -qx -- '- \[blocker\] B2 \[blind\] src/c.ts:3 — off by one' <<<"$OUT" \
  && grep -qx -- '- \[note\] N3 \[blind\] the docs are stale' <<<"$OUT" && ! grep -q 'ticket-unavailable' <<<"$OUT" \
  && ok "(r23) one text-free row per finding in pairing order: two blind blockers on lane B1 share its pair, paired then absorbed, the added one's fate is B2, the siteless note's N3, a lone dismissal comes last, a lane row has no category; a ticket-unavailable note has no row and is not added" \
  || bad "(r23) f=$(jq -c .f <<<"$RJ")"

printf '%s\n' '{"head":"not-a-sha","mode":"bogus","blind_status":"no-findings","ticket_source":"svn","record":"yes","t0":"soon","lead_model":"a b <c>","self":"mode"}' > "$T/tel-bad.json"
RJ="$(devjs "$(bash "$TOOL" "$T/lane-v.md" "$T/plain-v.md" --telemetry "$T/tel-bad.json")")"
jq -e '.head == null and .base == null and .t0 == null and .tr == null and .mode == null and .h == null and .blind_status == null and .self == null
  and .ctx == {ticket_source: null, record: null, files: null, added: null, deleted: null} and .m == {lead: null, blind: null} and .rel.review_toolkit == null' <<<"$RJ" >/dev/null \
  && ok "(r46) a key the telemetry file lacks and a value outside its key's form are each null" || bad "(r46) json=$RJ"
printf '%s\n' '[1]' > "$T/tel-array.json"; printf '%s\n' '{"a":' > "$T/tel-broken.json"
for f in "$T/tel-array.json" "$T/tel-broken.json" "$T/no-such-tel.json"; do
  OUT="$(bash "$TOOL" "$T/lane-v.md" "$T/plain-v.md" --telemetry "$f" 2>"$T/err")"; RC=$?
  [ "$RC" -eq 2 ] && [ -z "$OUT" ] && grep -q 'cannot read the telemetry file' "$T/err" \
    && ok "(r47) a --telemetry file that is not one readable JSON object ($(basename "$f")) is exit 2, and nothing is joined" || bad "(r47) $f rc=$RC err=$(cat "$T/err")"
done

{ printf '%s\n' 'verdict: needs-work' 'reviewed: abc' '' '## Findings' ''
  for i in $(seq 160); do printf -- '- [blocker] B%s src/module-%s/handler-%s.ts:%s — the handler drops the retry header\n  Scenario: a 503 → the request is lost\n' "$i" "$i" "$i" "$i"; done; } > "$T/lane-320.md"
{ printf '%s\n' 'verdict: approve' '## Findings'; for i in $(seq 160); do printf -- '- [note] N%s lib/other-%s/thing-%s.ts:%s — a naming nit\n' "$i" "$i" "$i" "$i"; done; } > "$T/plain-320.md"
OUT="$(bash "$TOOL" "$T/lane-320.md" "$T/plain-320.md")"; RJ="$(devjs "$OUT")"
[ "$(jq '.f | length' <<<"$RJ")" = 150 ] && [ "$(jq .cut <<<"$RJ")" = 170 ] && [ "$(printf '%s\n' "$OUT" | wc -c)" -lt 65536 ] \
  && [ "$(jq -c '[.f[0, 149] | [.src, .pair]]' <<<"$RJ")" = '[["lead",null],["lead",null]]' ] \
  && ok "(r26) a join of 320 findings lists 150 rows, the disagreements first, counts 170 in cut, and stays under 65,536 bytes ($(printf '%s\n' "$OUT" | wc -c | tr -d ' '))" \
  || bad "(r26) rows=$(jq '.f | length' <<<"$RJ") cut=$(jq .cut <<<"$RJ") bytes=$(printf '%s\n' "$OUT" | wc -c)"

lead needs-work 'Not mergeable yet.' 'Fix B1, B2 and N1.' -- '- [blocker] B1 [Routing] app/users/[id]/page.tsx:12 — the param is read as a number' \
  '- [blocker] B2 [Security] src/a.ts:10 — injection' '- [note] N1 [Style] app/(shop)/[[...slug]]/page.tsx:3 — dead branch' > "$T/lead-routes.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 app/posts/[id]/page.tsx:12 — the param is read as a number' \
  '- [blocker] B2 see [x](src/a.ts:10) — injection' > "$T/plain-routes.md"
OUT="$(bash "$TOOL" "$T/lead-routes.md" "$T/plain-routes.md" --format report)"; RR="$(devjs "$OUT")"
grep -qxF -- '- [blocker] B2 [lane+blind] [Security] src/a.ts:10 — injection' <<<"$OUT" \
  && grep -qxF -- '- [blocker] B1 [Routing] app/users/[id]/page.tsx:12 — the param is read as a number' <<<"$OUT" \
  && grep -qxF -- '- [blocker] B3 [blind] app/posts/[id]/page.tsx:12 — the param is read as a number' <<<"$OUT" \
  && [ "$(jq -c '[.f[] | [.src, .path, .line, (.pair != null)]]' <<<"$RR")" = '[["blind","app/posts/[id]/page.tsx",12,false],["lead","app/users/[id]/page.tsx",12,false],["lead","src/a.ts",10,true],["blind","src/a.ts",10,true],["lead","app/(shop)/[[...slug]]/page.tsx",3,false]]' ] \
  && ok "(r28) a route path is read whole, [x](src/a.ts:10) yields src/a.ts:10, and two route files at one line do not pair" || bad "(r28) f=$(jq -c .f <<<"$RR") $(printf '%s\n' "$OUT" | grep '^- ')"

RB="reviewed: $(printf 'a%.0s' $(seq 40))"; LBY='reviewed-by: second-shift run r1 (v1)'
printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' '## Findings' '' 'None.' > "$T/lane-ready.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/x.ts:4 — the banner asks "Ready to merge?" before the save completes' \
  '  Scenario: click save → the banner still says "Ready to merge?"' > "$T/plain-ready.md"
OUT="$(bash "$TOOL" "$T/lane-ready.md" "$T/plain-ready.md")"; printf '%s\n' "$OUT" > "$T/joined-ready.md"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-ready.md")"; RC=$?
[ "$RC" -eq 0 ] && grep -qxF -- '- [blocker] B1 [blind] src/x.ts:4 — the banner asks "Ready to merge" before the save completes' <<<"$OUT" \
  && grep -qxF '  Scenario: click save → the banner still says "Ready to merge"' <<<"$OUT" \
  && ok "(r29) a blind blocker quoting Ready to merge? is added without the question mark, and the joined verdict passes verdict-check" \
  || bad "(r29) rc=$RC: $CHECK"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' \
  '## Findings' '' 'None.' '' '## Notes' '' 'A process note.' > "$T/lane-approve.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [note] N1 src/u.ts:7 — the helper repeats a literal the repo keeps as a constant' \
  '  Scenario: the constant changes → this helper keeps the old value' '  Fix: use the constant' '- [note] N2 src/v.ts:2 — a second convention break' > "$T/plain-notes.md"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-notes.md")"; printf '%s\n' "$OUT" > "$T/joined-notes.md"; RJ="$(devjs "$OUT")"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-notes.md")"; RC=$?
ABOVE="$(above "$OUT")"
[ "$RC" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qx 'Not mergeable yet.' <<<"$ABOVE" && grep -qx 'Fix the \[blind\] findings in Findings.' <<<"$ABOVE" \
  && grep -qxF -- '- [note] N1 [blind] src/u.ts:7 — the helper repeats a literal the repo keeps as a constant' <<<"$ABOVE" \
  && grep -qxF '  Fix: use the constant' <<<"$ABOVE" && grep -qxF -- '- [note] N2 [blind] src/v.ts:2 — a second convention break' <<<"$ABOVE" && ! grep -qx 'None.' <<<"$ABOVE" \
  && jq -e '.vd.lead == "approve" and ([.f[] | select(.src == "blind") | .fate] == ["N1","N2"])' <<<"$RJ" >/dev/null \
  && ok "(r30) an unmatched blind note is added as a [blind] note with its continuation, flips an approve, its fate is its posted id, and the joined verdict passes verdict-check" \
  || bad "(r30) rc=$RC check=$CHECK json=$RJ"

printf '%s\n' 'verdict: needs-work' "$RB" "$LBY" '' '## Summary' '' 'Not mergeable yet.' 'Fix B1 and N4.' '' \
  '## Findings' '' '- [blocker] B1 src/w.ts:40 — the retry loops forever' '  Scenario: a 409 → no exit' '  Fix: stop after three tries' \
  '- [note] N4 src/u.ts:8 — a literal the repo keeps as a constant' '  Fix: use the constant' > "$T/lane-mixed.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [note] N1 src/u.ts:6 — the same literal' '- [note] N2 src/w.ts:41 — the loop has no bound' '- [note] N3 src/x.ts:1 — a new one' > "$T/plain-near.md"
OUT="$(bash "$TOOL" "$T/lane-mixed.md" "$T/plain-near.md")"; RJ="$(devjs "$OUT")"; printf '%s\n' "$OUT" > "$T/joined-near.md"
ABOVE="$(above "$OUT")"
bash "$HERE/verdict-check.sh" "$T/joined-near.md" >/dev/null && [ "$(grep -c '^- \[note\]' <<<"$ABOVE")" -eq 2 ] \
  && grep -qxF -- '- [note] N5 [blind] src/x.ts:1 — a new one' <<<"$ABOVE" && ! grep -q 'the same literal\|the loop has no bound' <<<"$ABOVE" \
  && jq -e '([.f[] | select(.src == "blind") | .fate] | sort) == ["N5","paired","paired"]' <<<"$RJ" >/dev/null \
  && ok "(r31) a blind note within 3 lines of a lane note or blocker is not listed again; an unmatched one takes the id after the lane's highest N" \
  || bad "(r31) json=$RJ findings=$(grep '^- \[' <<<"$ABOVE" | tr '\n' '|')"

OUT="$(bash "$TOOL" "$T/lead-clean.md" "$T/plain-notes.md" --format report)"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [note] N1 [blind] src/u.ts:7 — the helper repeats a literal the repo keeps as a constant' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["N1","N2"]' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(r32) --format report adds a blind-only note, and it turns the report's approve into a needs-work" || bad "(r32) $(devjs "$OUT")"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' '## Findings' '' 'None.' '' '## Notes' '' \
  '- decided: `src/u.ts:7` blind N1 — the helper keeps the literal local — the ticket: "keep the literal local to the helper"' 'A process note that names src/v.ts:2 after its first word.' > "$T/lane-prescribed.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [note] N1 src/u.ts:8 — the helper is an abstraction nothing needs' > "$T/plain-prescribed.md"
OUT="$(bash "$TOOL" "$T/lane-prescribed.md" "$T/plain-prescribed.md")"; printf '%s\n' "$OUT" > "$T/joined-prescribed.md"; RJ="$(devjs "$OUT")"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-prescribed.md")"; RC=$?
OUT2="$(bash "$TOOL" "$T/lane-prescribed.md" "$T/plain-notes.md")"; RJ2="$(devjs "$OUT2")"
ABOVE="$(above "$OUT")"; ABOVE2="$(above "$OUT2")"
[ "$RC" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q '^- \[note\]' <<<"$ABOVE" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["decided"]' <<<"$RJ" >/dev/null \
  && [ "$(head -n 1 <<<"$OUT2")" = 'verdict: needs-work' ] && grep -qxF -- '- [note] N1 [blind] src/v.ts:2 — a second convention break' <<<"$ABOVE2" \
  && ! grep -q '^- \[note\] .*src/u.ts' <<<"$ABOVE2" && jq -e '([.f[] | select(.src == "blind") | .fate] | sort) == ["N1","decided"]' <<<"$RJ2" >/dev/null \
  && ok "(r33) a blind note a lane decided line names as blind N1 is left out, its fate decided, and the approve stands; a site later in a plain Notes line does not match" \
  || bad "(r33) rc=$RC check=$CHECK json=$RJ json2=$RJ2"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' '## Findings' '' 'None.' '' '## Notes' '' \
  '- decided: src/a.ts:10 — the cache layer — the ticket: "add a cache layer"' \
  '- dropped: src/b.ts:4 blind B2 — the loop is quadratic — the list holds at most three items: src/b.ts:1' > "$T/lane-judged-beside.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:12 — the migration overwrites customer rows' \
  '- [blocker] B2 src/b.ts:4 — the loop is quadratic' '- [blocker] B3 src/b.ts:6 — the loop reads past the end' > "$T/plain-beside.md"
OUT="$(bash "$TOOL" "$T/lane-judged-beside.md" "$T/plain-beside.md")"; RJ="$(devjs "$OUT")"; F="$(findings "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [blind] src/a.ts:12 — the migration overwrites customer rows' <<<"$F" \
  && grep -qxF -- '- [blocker] B2 [blind] src/b.ts:6 — the loop reads past the end' <<<"$F" && ! grep -q 'quadratic' <<<"$F" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] | sort == ["B1","B2","judged-out"]' <<<"$RJ" >/dev/null \
  && ok "(r33b) a decided line with a site alone and a dropped line naming blind B2 leave out only B2: unjudged blind blockers 2 lines from either are added and flip the approve" \
  || bad "(r33b) json=$RJ findings=$(tr '\n' '|' <<<"$F")"

sed 's/^- decided: `src\/u.ts:7` blind N1 — .*$/- `src\/u.ts:7` — the record prescribes the helper: "keep the literal local to the helper"/' "$T/lane-prescribed.md" > "$T/lane-inventory.md"
OUT="$(bash "$TOOL" "$T/lane-inventory.md" "$T/plain-prescribed.md")"; RJ="$(devjs "$OUT")"
ABOVE="$(above "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [note] N1 [blind] src/u.ts:8 — the helper is an abstraction nothing needs' <<<"$ABOVE" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["N1"]' <<<"$RJ" >/dev/null \
  && ok "(r34) a lane Notes line that starts with a site and quotes a decision, but is no decided or dropped line, leaves out no blind note: the note is added and the approve flips" \
  || bad "(r34) json=$RJ findings=$(grep '^- \[' <<<"$ABOVE" | tr '\n' '|')"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' '## Findings' '' 'None.' '' '## Notes' '' \
  '- dropped: blind B1 — the docs name the old flag — `git grep -n old-flag docs/` finds no match' > "$T/lane-dropid.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 the docs name the old flag' '- [blocker] B2 src/q.ts:3 — a crash' > "$T/plain-siteless.md"
OUT="$(bash "$TOOL" "$T/lane-dropid.md" "$T/plain-siteless.md")"; RJ="$(devjs "$OUT")"; F="$(findings "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [blind] src/q.ts:3 — a crash' <<<"$F" && ! grep -q 'old flag' <<<"$F" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["judged-out","B1"]' <<<"$RJ" >/dev/null \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 2 blind alone; blind flipped the verdict' <<<"$OUT" \
  && ok "(r48) a dropped line that names a siteless blind blocker by its id leaves it out, its fate judged-out, still counted as blind alone; the other blocker is added" \
  || bad "(r48) json=$RJ findings=$(tr '\n' '|' <<<"$F")"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 the docs name the old flag' > "$T/plain-one.md"
OUT1="$(bash "$TOOL" "$T/lane-dropid.md" "$T/plain-one.md")"
[ "$(head -n 1 <<<"$OUT1")" = 'verdict: approve' ] && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 1 blind alone' <<<"$OUT1" \
  && ok "(r49) when the lane drops the only blind finding, the approve stands and the line has no flip suffix" || bad "(r49) $(tr '\n' '|' <<<"$OUT1")"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' '## Findings' '' '- [note] N1 src/b.ts:5 — slow' '' '## Notes' '' \
  '- dropped: src/b.ts:6 blind B1 — the loop is quadratic — the list holds at most three items: src/b.ts:2' > "$T/lane-dropnote.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/b.ts:6 — the loop is quadratic' > "$T/plain-quad.md"
OUT="$(bash "$TOOL" "$T/lane-dropnote.md" "$T/plain-quad.md")"; RJ="$(devjs "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q '\[blind' <<<"$(above "$OUT")" && grep -qxF -- '- [note] N1 src/b.ts:5 — slow' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["judged-out"]' <<<"$RJ" >/dev/null \
  && ok "(r50) a dropped line naming a blind blocker near a lane note wins: the note takes no [blind: blocker] tag and the fate is judged-out" \
  || bad "(r50) json=$RJ body=$(above "$OUT" | tr '\n' '|')"

printf '%s\n' 'verdict: needs-work' "$RB" "$LBY" '' '## Summary' '' 'Not mergeable yet.' 'Fix B1.' '' '## Findings' '' '- [blocker] B1 src/b.ts:5 — the loop never ends' '' '## Notes' '' \
  '- dropped: src/b.ts:6 blind B1 — the loop is quadratic — the list holds at most three items: src/b.ts:2' > "$T/lane-dropblk.md"
OUT="$(bash "$TOOL" "$T/lane-dropblk.md" "$T/plain-quad.md")"; RJ="$(devjs "$OUT")"
grep -qxF -- '- [blocker] B1 src/b.ts:5 — the loop never ends' <<<"$OUT" && ! grep -q 'lane+blind' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["judged-out"]' <<<"$RJ" >/dev/null \
  && ok "(r51) a dropped line naming a blind blocker beside a lane blocker keeps the lane blocker untagged: no [lane+blind]" || bad "(r51) json=$RJ"

sed 's/^- dropped: blind B1 /- dropped: pass-1 B1 /' "$T/lane-dropid.md" > "$T/lane-droppass1.md"
OUT="$(bash "$TOOL" "$T/lane-droppass1.md" "$T/plain-one.md")"; RJ="$(devjs "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [blind] the docs name the old flag' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["B1"]' <<<"$RJ" >/dev/null \
  && ok "(r52) a dropped line naming pass-1 B1 does not match blind B1: the blind blocker is added and flips the approve" || bad "(r52) json=$RJ"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [note] N1 src/u.ts:7 — the helper repeats a literal' '  Scenario: the constant changes → stale value' \
  '  Evidence: src/k.ts:3 holds the constant' '  Callers: src/a.ts:1' '  More: src/b.ts:2' '  Fix: use the constant' > "$T/plain-long.md"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-long.md")"; printf '%s\n' "$OUT" > "$T/joined-long.md"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-long.md")"; RC=$?
REP="$(bash "$TOOL" "$T/lead-clean.md" "$T/plain-long.md" --format report)"; printf '%s\n' "$REP" > "$T/joined-long-report.md"
CHECK2="$(bash "$HERE/verdict-check.sh" "$T/joined-long-report.md")"; RC2=$?
N="$(findings "$OUT" | awk '/^- \[note\] N1 \[blind\] / { on = 1; print; next } on && /^  / { print; next } { on = 0 }')"
[ "$RC" -eq 0 ] && [ "$RC2" -eq 0 ] && [ "$(grep -c '' <<<"$N")" -eq 4 ] \
  && grep -qxF '  Callers: src/a.ts:1 More: src/b.ts:2 Fix: use the constant' <<<"$N" \
  && ok "(r35) a blind note longer than four lines keeps three continuation lines, the later ones appended to the third, and the joined body passes verdict-check in both modes" \
  || bad "(r35) rc=$RC rc2=$RC2 check=$CHECK check2=$CHECK2 note=$N"

printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' \
  '## Findings' '' 'None open. 1 resolved, listed in ## Notes.' '' '## Notes' '' \
  'A process note.' '' '<details><summary>1 resolved</summary>' '' '- resolved: src/w.ts:40 — the retry loops forever — fixed' '</details>' > "$T/lane-resolved.md"
OUT="$(bash "$TOOL" "$T/lane-resolved.md" "$T/plain-ready.md")"; printf '%s\n' "$OUT" > "$T/joined-resolved.md"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-resolved.md")"; RC=$?
F="$(findings "$OUT")"
[ "$RC" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && ! grep -q '^None' <<<"$F" \
  && grep -q '^- \[blocker\] B1 \[blind\] src/x.ts:4 ' <<<"$F" && grep -qxF -- '- resolved: src/w.ts:40 — the retry loops forever — fixed' <<<"$OUT" \
  && ok "(r42) a blind blocker drops the lane's None open. line, keeps the resolved fold, and the joined verdict passes verdict-check" \
  || bad "(r42) rc=$RC check=$CHECK findings=$(tr '\n' '|' <<<"$F")"

# ---- a later review: --changed names the lines changed since the last reviewed head ----
printf '%s\n' 'src/new.ts:9-15' 'src/other.ts:1-3' > "$T/changed.txt"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/old.ts:40 — a defect on code the last review read' '  Scenario: x → y' \
  '- [blocker] B2 src/new.ts:12 — a defect on a changed line' '  Scenario: n = 0 → crash' '- [blocker] B3 the docs name the old flag' \
  '- [note] N1 src/old.ts:41 — a style point on unchanged code' '- [note] N2 src/new.ts:5 — a note on an unchanged line of a changed file' \
  '- [note] N3 new.ts:14 — a note on a changed line, named by its file name' > "$T/plain-later.md"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-later.md" --changed "$T/changed.txt")"; RC=$?; RJ="$(devjs "$OUT")"
F="$(findings "$OUT")"; printf '%s\n' "$OUT" > "$T/joined-later.md"
CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-later.md")"; RC2=$?
[ "$RC" -eq 0 ] && [ "$RC2" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] \
  && grep -qxF -- '- [blocker] B1 [blind] src/new.ts:12 — a defect on a changed line' <<<"$F" \
  && grep -qxF -- '- [blocker] B2 [blind] the docs name the old flag' <<<"$F" \
  && grep -qxF -- '- [note] N1 [blind] new.ts:14 — a note on a changed line, named by its file name' <<<"$F" \
  && ! grep -q 'src/old.ts\|src/new.ts:5' <<<"$(above "$OUT")" && [ "$(grep -c '^- \[' <<<"$F")" -eq 3 ] \
  && jq -e '([.f[] | select(.src == "blind") | .fate] | sort) == ["B1","B2","N1","dropped-unchanged","dropped-unchanged","dropped-unchanged"] and .v == 6' <<<"$RJ" >/dev/null \
  && ok "(r36) with a changed-line set, a plain blocker and notes outside it are left out and counted; one inside it, one named by its file name and a siteless one are added, and the body passes verdict-check" \
  || bad "(r36) rc=$RC check=$RC2 $CHECK json=$RJ findings=$(tr '\n' '|' <<<"$F")"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/old.ts:40 — a defect on code the last review read' '- [note] N1 src/other.ts:7 — a note four lines from a hunk' > "$T/plain-unchanged.md"
printf '%s\n' 'verdict: approve' '## Findings' 'None.' > "$T/plain-clean.md"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-unchanged.md" --changed "$T/changed.txt")"; RJ="$(devjs "$OUT")"
[ "$(above "$OUT")" = "$(above "$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-clean.md")")" ] \
  && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q '\[blind\]' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | [.class, .fate]] == [["b","dropped-unchanged"],["n","dropped-unchanged"]]' <<<"$RJ" >/dev/null \
  && ok "(r37) when every plain finding is on an unchanged line, the lane's approve stands as written and both rows' fate is dropped-unchanged" \
  || bad "(r37) json=$RJ body=$(above "$OUT" | tr '\n' '|')"

: > "$T/changed-empty.txt"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-later.md" --changed "$T/changed-empty.txt")"; RJ="$(devjs "$OUT")"
grep -qxF -- '- [blocker] B1 [blind] the docs name the old flag' <<<"$OUT" && [ "$(grep -c '^- \[' <<<"$(findings "$OUT")")" -eq 1 ] \
  && jq -e '[.f[] | select(.fate == "dropped-unchanged")] | length == 5' <<<"$RJ" >/dev/null \
  && ok "(r38) an empty set (the same head reviewed again) leaves out every sited plain finding and keeps the siteless one" || bad "(r38) json=$RJ"

OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-later.md" --changed "$T/no-such-set.txt" 2>"$T/err")"; RC=$?
[ "$RC" -eq 2 ] && [ -z "$OUT" ] && grep -q 'cannot read the changed-line set' "$T/err" \
  && ok "(r39) an unreadable changed-line set is exit 2, as an unreadable lane draft is, and nothing is joined" || bad "(r39) rc=$RC out=$OUT"

OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-later.md")"; RJ="$(devjs "$OUT")"
[ "$(grep -c '^- \[[a-z]*\] [BN][0-9]* \[blind\]' <<<"$OUT")" -eq 6 ] && grep -qxF -- '- [blocker] B1 [blind] src/old.ts:40 — a defect on code the last review read' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate | test("^[BN][0-9]+$")] == [true,true,true,true,true,true]' <<<"$RJ" >/dev/null \
  && ok "(r40) with no changed-line set, as in a first review or review-lead's join, every unpaired plain finding is added" || bad "(r40) json=$RJ"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 b/src/new.ts:12 — crash on n = 0' \
  '- [note] N1 /work/repo/src/new.ts:13 — a note on a changed line, named by an absolute path' \
  '- [blocker] B2 xsrc/new.ts:12 — a defect in another file whose name ends like a changed one' > "$T/plain-longer.md"
OUT="$(bash "$TOOL" "$T/lane-approve.md" "$T/plain-longer.md" --changed "$T/changed.txt")"; RJ="$(devjs "$OUT")"; F="$(findings "$OUT")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] \
  && grep -qxF -- '- [blocker] B1 [blind] b/src/new.ts:12 — crash on n = 0' <<<"$F" \
  && grep -qxF -- '- [note] N1 [blind] /work/repo/src/new.ts:13 — a note on a changed line, named by an absolute path' <<<"$F" \
  && [ "$(grep -c '^- \[' <<<"$F")" -eq 2 ] && jq -e '[.f[] | select(.fate == "dropped-unchanged")] | length == 1' <<<"$RJ" >/dev/null \
  && ok "(r41) a site whose path is longer than the range's path, after a /, is on the changed line; a path that only ends with the same letters is not" \
  || bad "(r41) json=$RJ findings=$(tr '\n' '|' <<<"$F")"

# ---- --demoted: the lane's later-round notes name the plain findings it demoted ----
printf '%s\n' 'docs/a.md:1-20' 'docs/b.md:1-20' 'src/a.ts:1-20' > "$T/changed-demoted.txt"
# lane_notes <later-round note lines...>: an approve draft whose Notes hold them
lane_notes() { printf '%s\n' 'verdict: approve' "$RB" "$LBY" '' '## Summary' '' 'Mergeable as it is.' 'Read the later-round notes in ## Notes.' '' '## Findings' '' 'None.' '' '## Notes' '' "$@"; }
notes() { printf '%s\n' "$1" | grep '^- later-round note:'; }
fates() { jq -c '[.f[] | select(.src == "blind") | [.id, .fate]] | sort' <<<"$(devjs "$1")"; }
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 docs/a.md:7 — the table lacks a row' '  Scenario: no config → no check' \
  '- [blocker] B2 docs/b.md:3 — the step names no owner' '- [note] N1 docs/b.md:4 — the step repeats a word' > "$T/plain-md.md"
# Each row is the case, the note as the lane wrote it and the note as the join prints it. The first two rows alone name
# ids that the blind draft holds, so the fates in (r64) come from them.
cat > "$T/note-rows.txt" <<'EOF'
(r65) one id|docs/a.md:7 blind B1 — the table lacks a row (a [blocker] on fix line docs/a.md:7, demoted in round 3)|docs/a.md:7 — the table lacks a row (a [blocker] on fix line docs/a.md:7, demoted in round 3)
(r65) two ids|docs/b.md:3 blind B2, blind N1 — the step is unclear, as blind B9 — said (a [blocker] on fix line docs/b.md:3, demoted in round 3)|docs/b.md:3 — the step is unclear, as blind B9 — said (a [blocker] on fix line docs/b.md:3, demoted in round 3)
(r66) in parentheses|`docs/a.md:7` (blind B7) — one|`docs/a.md:7` — one
(r66) in backticks|`docs/b.md:3` `blind B8` — two|`docs/b.md:3` — two
(r66) after a space|docs/b.md:4 blind N7 blind N8 — three|docs/b.md:4 — three
(r66) no id|docs/c.md:9 — four, no id|docs/c.md:9 — four, no id
(r69) after each site|`docs/a.md:7` blind B7, `docs/b.md:3` blind N7 — one|`docs/a.md:7`, `docs/b.md:3` — one
(r69) in parentheses after each site|`docs/a.md:7` (blind B7), `docs/b.md:3` (`blind B8`, `blind N7`) — two|`docs/a.md:7`, `docs/b.md:3` — two
(r69) inside the backticks|`docs/a.md:7 blind B7`, `docs/b.md:3 blind N7` — three|`docs/a.md:7`, `docs/b.md:3` — three
(r69) before each site|blind B7, `docs/a.md:7`, blind N7, `docs/b.md:3` — four|`docs/a.md:7`, `docs/b.md:3` — four
(r69) in brackets|[docs/a.md:7] [blind B7] [docs/b.md:3] [blind N7] — five|[docs/a.md:7] [docs/b.md:3] — five
EOF
{ lane_notes; cut -d'|' -f2 "$T/note-rows.txt" | sed 's/^/- later-round note: /'; } > "$T/lane-demoted.md"
OUT="$(bash "$TOOL" "$T/lane-demoted.md" "$T/plain-md.md" --changed "$T/changed-demoted.txt" --demoted)"; RC=$?
printf '%s\n' "$OUT" > "$T/joined-demoted.md"; CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-demoted.md")"; RC2=$?
[ "$RC" -eq 0 ] && [ "$RC2" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q '\[blind' <<<"$OUT" && [ "$(findings "$OUT" | grep -v '^$')" = None. ] \
  && [ "$(fates "$OUT")" = '[["B1","demoted"],["B2","demoted"],["N1","demoted"]]' ] && jq -e '.v == 6' <<<"$(devjs "$OUT")" >/dev/null \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 3 blind alone' <<<"$OUT" \
  && ok "(r64) with --demoted, later-round notes that name blind findings in markdown files, one on a line and two on one line, leave them out: the approve stands, their fate is demoted and they are counted" \
  || bad "(r64) rc=$RC check=$CHECK fates=$(fates "$OUT") findings=$(findings "$OUT" | tr '\n' '|')"
[ "$(notes "$OUT" | grep -c '')" -eq "$(grep -c '' "$T/note-rows.txt")" ] || bad "(r65) $(notes "$OUT" | grep -c '') notes printed"
i=0
while IFS='|' read -r c _ want; do
  i=$((i + 1)); got="$(notes "$OUT" | sed -n "${i}p")"
  [ "$got" = "- later-round note: $want" ] && ok "$c: the printed note loses each blind id before its first dash and keeps the rest" || bad "$c: $got"
done < "$T/note-rows.txt"

printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:7 — the guard in docs/a.md:7 is not applied' '- [note] N1 docs/a.md:9 — a word is repeated' > "$T/plain-code.md"
lane_notes '- later-round note: docs/a.md:7 blind B1, blind N1 — the guard (a [blocker] on fix line docs/a.md:7, demoted in round 3)' > "$T/lane-code.md"
OUT="$(bash "$TOOL" "$T/lane-code.md" "$T/plain-code.md" --changed "$T/changed-demoted.txt" --demoted)"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [blind] src/a.ts:7 — the guard in docs/a.md:7 is not applied' <<<"$OUT" \
  && [ "$(fates "$OUT")" = '[["B1","B1"],["N1","demoted"]]' ] && ! grep -q 'blind [BN]' <<<"$(notes "$OUT")" \
  && ok "(r67) with --demoted, a named blind blocker whose first path:line is in a code file is added and flips the approve, the named markdown note beside it is left out" \
  || bad "(r67) fates=$(fates "$OUT") $(above "$OUT" | tr '\n' '|')"

OUT="$(bash "$TOOL" "$T/lane-demoted.md" "$T/plain-md.md" --changed "$T/changed-demoted.txt")"
[ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [blind] docs/a.md:7 — the table lacks a row' <<<"$OUT" \
  && [ "$(fates "$OUT")" = '[["B1","B1"],["B2","B2"],["N1","N1"]]' ] && [ "$(notes "$OUT")" = "$(notes "$(cat "$T/lane-demoted.md")")" ] \
  && ok "(r68) without --demoted, a later-round note takes no blind finding out and is printed as written" || bad "(r68) fates=$(fates "$OUT") $(notes "$OUT")"

# headof <output> <text>: the finding line each line holding <text> sits under (itself when it is one)
headof() { printf '%s\n' "$1" | awk -v t="$2" '/^- \[/ { h = $0 } index($0, t) { print (h == "" ? "none" : h) }'; }
printf '%s\n' 'verdict: needs-work' "reviewed: $SHA" '' '## Findings' '' '- [blocker] B1 src/a.ts:20 — lane defect' '  Scenario: a → b' \
  '- [note] N1 src/a.ts:40 — lane note' '- [note] N2 src/a.ts:60 — Dismissed. not reachable' > "$T/lane-sites.md"
printf '%s\n' 'verdict: approve' "reviewed: $SHA" '' '## Findings' '' 'None.' > "$T/lane-none.md"
sed '1s/.*/verdict: approve/' "$T/lane-sites.md" > "$T/lane-sites-approve.md"
miss=""
for lanef in "$T/lane-sites.md" "$T/lane-sites-approve.md" "$T/lane-none.md"; do
  for d in 0 1 2 3 4 5; do
    printf '%s\n' 'verdict: needs-work' '## Findings' "- [blocker] B1 src/a.ts:$((20 + d)) — plain beside the blocker $d" "  Scenario: plain $d" \
      "- [blocker] B2 src/a.ts:$((60 - d)) — plain beside the dismissal $d" "- [note] N1 src/a.ts:$((60 + d)) — plain note beside the dismissal $d" \
      "- [note] N2 src/a.ts:$((40 + d)) — plain note beside the note $d" "- [blocker] B3 src/a.ts:$((40 - d)) — plain beside the note $d" "  Scenario: note $d" > "$T/plain-sites.md"
    OUT="$(bash "$TOOL" "$lanef" "$T/plain-sites.md")"
    [ "$(head -n 1 <<<"$OUT")" != 'verdict: approve' ] || miss="$miss [approve: $(basename "$lanef") $d]"
    printf '%s\n' 'verdict: needs-work' '## Findings' "- [blocker] B1 src/a.ts:$((20 + d)) — merged $d" "- [blocker] B3 src/a.ts:$((40 - d)) — merged $d" > "$T/plain-merge.md"
    [ "$(bash "$TOOL" "$lanef" "$T/plain-merge.md" | head -n 1)" != 'verdict: approve' ] || miss="$miss [approve with merged blockers: $(basename "$lanef") $d]"
    for t in "— plain beside the blocker $d" "Scenario: plain $d" "— plain beside the dismissal $d"; do
      h="$(headof "$OUT" "$t")"
      [[ "$h" == '- [blocker] '* && "$h" != *$'\n'* ]] || miss="$miss [$t under: ${h:-nothing}]"
    done
    for t in "— plain beside the note $d" "Scenario: note $d"; do
      h="$(headof "$OUT" "$t")"
      [[ ( "$h" == '- [blocker] '* || "$h" == '- [note] N1 [blind: blocker] '* ) && "$h" != *$'\n'* ]] || miss="$miss [$t under: ${h:-nothing}]"
    done
    h="$(headof "$OUT" "— plain note beside the dismissal $d")"
    [[ "$h" == '- [note] N'*' [blind] '* ]] || miss="$miss [note beside the dismissal $d under: ${h:-nothing}]"
  done
done
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B4 src/a.ts:21 — the other defect' '  Scenario: p → q' > "$T/plain-one.md"
OUT="$(bash "$TOOL" "$T/lane-sites.md" "$T/plain-one.md")"
[ -z "$miss" ] && [ "$(findings "$OUT" | sed -n '/^- \[blocker\] B1 /,/^- \[note\] N1 /p')" = "$(printf '%s\n' '- [blocker] B1 [lane+blind] src/a.ts:20 — lane defect' '  Scenario: a → b' \
    '  blind B4: src/a.ts:21 — the other defect' '    Scenario: p → q' '- [note] N1 src/a.ts:40 — lane note')" ] \
  && ok "(r53) at every distance from a lane blocker, note or dismissal, under a needs-work or an approve header, each plain blocker joins with its text, as a blocker or under the [lane+blind] blocker or [blind: blocker] note it merged into, after the lane's own lines; a plain note beside a dismissal is added as [blind]; no join is an approve" \
  || bad "(r53)$miss $(findings "$OUT" | tr '\n' '|')"
printf '%s\n' 'verdict: needs-work' "reviewed: $SHA" 'reviewed-by: second-shift x' '' '## Summary' '' 'Not mergeable yet.' '' '## Findings' '' \
  '- [note] N1 src/a.ts:40 — the lookup is quadratic' '  Scenario: 10k rows → the page stalls' '  Evidence: src/a.ts:38 nests the scan' '  Fix: keep the lookup linear' > "$T/lane-full-note.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B2 src/a.ts:41 — the plain defect' '  Scenario: s → t' > "$T/plain-on-full.md"
bash "$TOOL" "$T/lane-full-note.md" "$T/plain-on-full.md" > "$T/joined-full.md"
bash "$HERE/verdict-check.sh" "$T/joined-full.md" >/dev/null \
  && [ "$(findings "$(cat "$T/joined-full.md")" | grep -A9 -F -- '- [note] N1 ' | sed '/^$/,$d')" = "$(printf '%s\n' '- [note] N1 [blind: blocker] src/a.ts:40 — the lookup is quadratic' '  Scenario: 10k rows → the page stalls' \
    '  Evidence: src/a.ts:38 nests the scan' '  Fix: keep the lookup linear (blind B2: src/a.ts:41 — the plain defect; Scenario: s → t)')" ] \
  && sed '/^  Evidence: /d' "$T/lane-full-note.md" > "$T/lane-three-note.md" && bash "$TOOL" "$T/lane-three-note.md" "$T/plain-on-full.md" > "$T/joined-three.md" \
  && bash "$HERE/verdict-check.sh" "$T/joined-three.md" >/dev/null \
  && [ "$(findings "$(cat "$T/joined-three.md")" | grep -A9 -F -- '- [note] N1 ' | sed '/^$/,$d' | tail -n 2)" = "$(printf '%s\n' '  Fix: keep the lookup linear' '  blind B2: src/a.ts:41 — the plain defect; Scenario: s → t')" ] \
  && ok "(r54) a plain blocker's text past a lane note's four-line limit joins into one line, in parentheses after a full note's Fix line, and the body passes verdict-check" \
  || bad "(r54) $(tr '\n' '|' < "$T/joined-full.md") $(tr '\n' '|' < "$T/joined-three.md" 2>/dev/null)"

# ---- --pass1: a pass-1 finding the lane draft does not account for is added back ----
p1draft() { printf '%s\n' 'verdict: needs-work' '## Findings' "$@"; }
# p1lane <verdict> <finding lines> -- <notes lines>: a lane draft in the grammar
p1lane() {
  local v="$1" s='Mergeable as it is.'; shift; [ "$v" = approve ] || s='Not mergeable yet.'
  printf '%s\n' "verdict: $v" "$RB" "$LBY" '' '## Summary' '' "$s" 'Nothing to do.' '' '## Findings' ''
  while [ "$1" != -- ]; do printf '%s\n' "$1"; shift; done; shift
  printf '%s\n' '' '## Notes' '' "$@"
}
checked() { printf '%s\n' "$1" > "$T/joined-p1.md"; CHECK="$(bash "$HERE/verdict-check.sh" "$T/joined-p1.md")"; }   # checked <body>: verdict-check.sh passes it
printf '%s\n' 'verdict: approve' '## Findings' 'None.' > "$T/blind-none.md"

p1draft '- [blocker] B2 src/a.ts:12 — the banner asks "Ready to merge?" too early' '  Scenario: click save → the old text' > "$T/p1-blocker.md"
OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/blind-none.md" --pass1 "$T/p1-blocker.md")"; RJ="$(devjs "$OUT")"; F="$(findings "$OUT")"
checked "$OUT" && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qx 'Not mergeable yet.' <<<"$OUT" && grep -qx 'Fix the findings in Findings.' <<<"$OUT" \
  && [ "$(sed '/^$/d' <<<"$F")" = "$(printf '%s\n' '- [blocker] B1 [pass-1] src/a.ts:12 — the banner asks "Ready to merge" too early' '  Scenario: click save → the old text')" ] \
  && ok "(r55) an approve that omits a pass-1 blocker becomes a needs-work that lists it with its text, and passes verdict-check" || bad "(r55) check=$CHECK $(tr '\n' '|' <<<"$OUT")"
jq -e '.v == 6 and .vd.lead == "approve" and [.f[] | [.src, .id, .class, .path, .line]] == [["lead","B1","b","src/a.ts",12]]' <<<"$RJ" >/dev/null \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 1 lane alone, 0 blind alone' <<<"$OUT" \
  && ok "(r55b) the added finding is on the lane side of the counts and the machine line, vd.lead is the session's own approve, and the line names no blind flip" || bad "(r55b) $RJ"
p1lane needs-work '- [blocker] B3 src/z.ts:1 — a lane defect' '- [note] N2 src/z.ts:30 — a lane note' -- 'A process note.' > "$T/lane-ids.md"
p1draft '- [blocker] B1 src/a.ts:12 — a pass-1 defect' '- [blocker] src/n.ts:4 — a defect with no id' '- [note] N1 src/b.ts:9 — a pass-1 note' > "$T/p1-mixed.md"
OUT="$(bash "$JOIN" "$T/lane-ids.md" '' --pass1 "$T/p1-mixed.md")"
checked "$OUT" && [ "$(findings "$OUT" | grep '^- ')" = "$(printf '%s\n' '- [blocker] B3 src/z.ts:1 — a lane defect' '- [blocker] B4 [pass-1] src/a.ts:12 — a pass-1 defect' \
    '- [blocker] B5 [pass-1] src/n.ts:4 — a defect with no id' '- [note] N2 src/z.ts:30 — a lane note' '- [note] N3 [pass-1] src/b.ts:9 — a pass-1 note')" ] \
  && ok "(r56) added findings take the next free ids, blockers before notes; one with no id is added too, and no blind draft is needed" || bad "(r56) check=$CHECK $(findings "$OUT" | tr '\n' '|')"
OUT="$(bash "$JOIN" "$T/lane-resolved.md" '' --pass1 "$T/p1-blocker.md")"
checked "$OUT" && ! grep -q '^None open' <<<"$OUT" && grep -q '^- \[blocker\] B1 \[pass-1\] ' <<<"$OUT" \
  && ok "(r56b) an added pass-1 finding drops the None open. line and keeps the resolved fold" || bad "(r56b) check=$CHECK $(tr '\n' '|' <<<"$OUT")"

p1draft '- [note] N1 src/u.ts:7 — a repeated literal' '  Scenario: a' '  Evidence: b' '  Callers: c' '  More: d' '  Fix: e' > "$T/p1-note.md"
OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/blind-none.md" --pass1 "$T/p1-note.md")"
checked "$OUT" && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [note] N1 [pass-1] src/u.ts:7 — a repeated literal' <<<"$OUT" \
  && grep -qxF '  Callers: c More: d Fix: e' <<<"$OUT" \
  && ok "(r57) an omitted pass-1 note is added, flips the approve and keeps within the four-line limit with all its text" || bad "(r57) check=$CHECK $(tr '\n' '|' <<<"$OUT")"
miss=""
for n in '- [note] N0 ticket-unavailable — no ticket' '- [note] N0 src/a.ts:1 — ticket-unavailable — no ticket'; do
  p1draft "$n" > "$T/p1-noticket.md"; OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/blind-none.md" --pass1 "$T/p1-noticket.md")"
  [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q 'ticket-unavailable' <<<"$OUT" || miss="$miss [$n]"
done
[ -z "$miss" ] && ok "(r58) a pass-1 ticket-unavailable note is never added, and the approve stands" || bad "(r58)$miss"

p1draft '- [blocker] B1 src/a.ts:12 — a pass-1 defect' > "$T/p1-one.md"
miss=""
for l in '- dropped: src/a.ts:12 pass-1 B1 — a pass-1 defect — `src/a.ts:12`' '- dropped: pass-1 B1 — a pass-1 defect — no output' \
  '- decided: src/a.ts:12 pass-1 B1 — a pass-1 defect — the ticket' '- later-round note: src/a.ts:12 pass-1 B1 — a pass-1 defect' \
  '- dropped: src/a.ts:12 blind B4, pass-1 B7, pass-1 B1 — a pass-1 defect — `src/a.ts:12`'; do
  p1lane approve 'None.' -- "$l" > "$T/lane-p1.md"; OUT="$(bash "$JOIN" "$T/lane-p1.md" '' --pass1 "$T/p1-one.md")"
  [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -qF '[pass-1]' <<<"$OUT" || miss="$miss [added: $l]"
done
for l in '- dropped: src/a.ts:12 B1 — a pass-1 defect — x' '- dropped: src/a.ts:12 blind B1 — a pass-1 defect — x' '- dropped: src/a.ts:12 pass-1 B11 — another — x' \
  '- dropped: src/a.ts:12 — a pass-1 defect, pass-1 B1 — x' '- later-round note: src/a.ts:12 — a pass-1 defect' 'pass-1 B1 is handled.' '- departed: D-n pass-1 B1 — x — decided by x (user-delegated)'; do
  p1lane approve 'None.' -- "$l" > "$T/lane-p1.md"; OUT="$(bash "$JOIN" "$T/lane-p1.md" '' --pass1 "$T/p1-one.md")"
  [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [pass-1] src/a.ts:12 — a pass-1 defect' <<<"$OUT" || miss="$miss [not added: $l]"
done
[ -z "$miss" ] && ok "(r59) pass-1 <id> before the first dash of a dropped, decided or later-round line accounts for the finding; a bare id, a blind id, a longer id, a later mention or another line does not" || bad "(r59)$miss"
p1draft '- [blocker] B1 src/a.ts:12 — one' '- [blocker] B2 src/a.ts:13 — two' '- [note] N1 src/b.ts:9 — three' > "$T/p1-three.md"
p1lane needs-work '- [blocker] B1 [pass-1 B1] [pass-1 B2] [Security] src/q.ts:80 — both' '- [note] N4 [pass-1 N1] src/b.ts:9 — three' -- 'A process note.' > "$T/lane-marks.md"
OUT="$(bash "$JOIN" "$T/lane-marks.md" '' --pass1 "$T/p1-three.md")"
p1lane needs-work '- [blocker] B1 src/a.ts:12 — one, pass-1 B1' '- [note] N1 src/b.ts:9 — three [pass-1 N1]' -- 'A process note.' > "$T/lane-unmarked.md"
OUT2="$(bash "$JOIN" "$T/lane-unmarked.md" '' --pass1 "$T/p1-three.md")"
[ "$(findings "$OUT")" = "$(findings "$(cat "$T/lane-marks.md")")" ] && [ "$(grep -c '^- \[[a-z]*\] [BN][0-9]* \[pass-1\] ' <<<"$OUT2")" -eq 3 ] \
  && ok "(r60) markers right after a finding's id account for each pass-1 finding they name, wherever the finding now sits; the same id or marker elsewhere on the line does not" \
  || bad "(r60) marked: $(findings "$OUT" | tr '\n' '|') unmarked: $(findings "$OUT2" | tr '\n' '|')"

OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/plain-unchanged.md" --changed "$T/changed.txt" --pass1 "$T/p1-one.md")"
[ "$(findings "$OUT" | sed '/^$/d')" = '- [blocker] B1 [pass-1] src/a.ts:12 — a pass-1 defect' ] \
  && ok "(r61) with a changed-line set, an omitted pass-1 finding on an unchanged line is added while a blind one is left out" || bad "(r61) $(tr '\n' '|' <<<"$OUT")"

miss=""
: > "$T/p1-empty.md"; printf '%s\n' 'The session ended early.' 'It wrote no ## Findings section.' > "$T/p1-nofindings.md"
for a in "" "--pass1" "--pass1 $T/no-such-draft.md" "--pass1 $T" "--pass1 $T/p1-empty.md" "--pass1 $T/p1-nofindings.md"; do
  # shellcheck disable=SC2086  # the words of one option
  OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/blind-none.md" $a 2>"$T/err")"; RC=$?
  [ "$RC" -eq 2 ] && [ -z "$OUT" ] && grep -q 'pass-1 draft' "$T/err" || miss="$miss [${a:-absent}: rc=$RC]"
done
OUT="$(bash "$JOIN" "$T/lead-clean.md" "$T/blind-none.md" --format report)"; RC=$?
[ -z "$miss" ] && [ "$RC" -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] \
  && ok "(r62) under --format verdict an absent or unreadable --pass1, an empty draft and one with no ## Findings line are exit 2 with no verdict; --format report joins without one" || bad "(r62)$miss report rc=$RC"

p1draft '- [blocker] B1 src/a.ts:14 — the blind wording' > "$T/blind-near.md"
OUT="$(bash "$JOIN" "$T/lane-approve.md" "$T/blind-near.md" --pass1 "$T/p1-one.md")"
checked "$OUT" && [ "$(findings "$OUT" | sed '/^$/d')" = "$(printf '%s\n' '- [blocker] B1 [lane+blind] [pass-1] src/a.ts:12 — a pass-1 defect' '  blind B1: src/a.ts:14 — the blind wording')" ] \
  && grep -qxF 'lane vs blind: 1 agreed, 0 rated differently, 0 lane alone, 0 blind alone' <<<"$OUT" \
  && ok "(r63) a blind blocker 2 lines from an added pass-1 blocker merges into it and keeps its text: one finding" || bad "(r63) check=$CHECK $(tr '\n' '|' <<<"$OUT")"

p1draft '- [blocker] B1 docs/a.md:7 — the table lacks a row' > "$T/p1-md.md"
lane_notes '- later-round note: docs/a.md:7 pass-1 B1, blind B1 — the table lacks a row (a [blocker] on fix line docs/a.md:7, demoted in round 3)' > "$T/lane-both.md"
OUT="$(bash "$JOIN" "$T/lane-both.md" "$T/p1-md.md" --pass1 "$T/p1-md.md" --changed "$T/changed-demoted.txt" --demoted)"
checked "$OUT" && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && [ "$(fates "$OUT")" = '[["B1","demoted"]]' ] \
  && [ "$(notes "$OUT")" = '- later-round note: docs/a.md:7 pass-1 B1 — the table lacks a row (a [blocker] on fix line docs/a.md:7, demoted in round 3)' ] \
  && ok "(r70) one later-round note that names a pass-1 id and a blind id accounts for both: neither is added, and only the blind id leaves the printed note" \
  || bad "(r70) check=$CHECK fates=$(fates "$OUT") $(tr '\n' '|' <<<"$OUT")"

# ---- --outsider: a blocker of the outsider session stands first until a record row or a code quote ends it ----
HOLE='src/open.ts:4 — any caller gets a member list'
p1draft "- [blocker] B1 $HOLE" '  Fix: ask for a login' '- [note] N1 src/open.ts:9 — a remark' '' '## Answers' '- [blocker] B9 not a finding' '## Old leaks' '- src/old.ts:3 — ids' > "$T/out.md"
rows() { printf '# R\n\n## Decision Ledger\n\n| ID | Decision | Resolution | Provenance | Kind |\n| --- | --- | --- | --- | --- |\n%s\n' "$2" > "$1"; }
rows "$T/rec-first.md" $'| D-1 | open list | Anyone, the names, 20 a call. | user-answered | intent |\n| D-2 | cache | x | user-delegated | intent |'
rows "$T/rec-head.md" $'| D-1 | open list | Anyone, the names, 20 a call. | user-answered | intent |\n| D-2 | cache | x | user-delegated | intent |\n| D-3 | open list | y. Added in build: z. | user-delegated | intent |'
RECS=(--record "$T/rec-head.md" --record-first "$T/rec-first.md")
ojoin() { OUT="$(bash "$JOIN" "$1" "${@:2}" --pass1 "$P1NONE" 2>"$T/err")"; RC=$?; }   # ojoin <lane draft> <blind draft> [flags]
risk() { grep '^- risk:' <<<"$OUT"; }
ADDED="- [blocker] B1 [outsider B1] $HOLE"

ojoin "$T/lane-approve.md" "$T/blind-none.md" --outsider "$T/out.md"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && grep -qx 'Not mergeable yet.' <<<"$OUT" \
  && [ "$(findings "$OUT" | sed '/^$/d')" = "$ADDED"$'\n''  Fix: ask for a login' ] && [ "$(risk)" = '- risk: critical — any caller gets a member list' ] \
  && ok "(o1) an approve that omits an outsider blocker becomes a needs-work that lists it, with the level critical and no note of that session" || bad "(o1) rc=$RC check=$CHECK $(tr '\n' '|' <<<"$OUT")"

p1lane needs-work '- [blocker] B1 src/z.ts:1 — a missing test' '- [blocker] B4 [pass-1 B2] [outsider B1] src/open.ts:4 — the list is open' '  Fix: a guard' '- [note] N1 src/z.ts:30 — a lane note' \
  -- '- risk: low — one file' > "$T/lane-hole.md"
p1draft "- [blocker] B1 $HOLE" '- [blocker] B2 src/open.ts:5 — any caller sends an email' '- [blocker] src/open.ts:6 — no bound' > "$T/out-three.md"
p1draft '- [blocker] B2 src/a.ts:12 — a pass-1 defect' > "$T/p1-b2.md"
OUT="$(bash "$JOIN" "$T/lane-hole.md" "$T/blind-none.md" --outsider "$T/out-three.md" --pass1 "$T/p1-b2.md" --changed "$T/changed.txt")"; checked "$OUT"
[ -z "$CHECK" ] && [ "$(findings "$OUT" | sed '/^$/d')" = "$(printf '%s\n' '- [blocker] B4 [pass-1 B2] [outsider B1] src/open.ts:4 — the list is open' '  Fix: a guard' \
    '- [blocker] B5 [outsider B2] src/open.ts:5 — any caller sends an email' '- [blocker] B6 [outsider] src/open.ts:6 — no bound' '- [blocker] B1 src/z.ts:1 — a missing test' '- [note] N1 src/z.ts:30 — a lane note')" ] \
  && [ "$(risk)" = '- risk: critical — the list is open' ] \
  && ok "(o2) outsider blockers go first, each in its own entry, also beside another one, on an unchanged line and with no id; a pass-1 marker beside one counts" || bad "(o2) check=$CHECK $(tr '\n' '|' <<<"$OUT")"

ojoin "$T/lane-hole.md" "$T/blind-none.md"
[ "$RC" -eq 0 ] && [ "$(findings "$OUT" | grep -m 1 '^- ')" = '- [blocker] B4 [pass-1 B2] [outsider B1] src/open.ts:4 — the list is open' ] && [ "$(risk)" = '- risk: critical — the list is open' ] \
  && ok "(o3) with no outsider draft, a marked lane blocker still goes first and raises the level" || bad "(o3) rc=$RC $(tr '\n' '|' <<<"$OUT")"

p1lane needs-work '- [blocker] B1 [outsider B1] [outsider B2] src/open.ts:4 — both' -- 'x' > "$T/lane-two.md"
ojoin "$T/lane-two.md" '' --outsider "$T/out-three.md"
[ "$(findings "$OUT" | grep '^- ' | cut -d' ' -f1-5)" = "$(printf '%s\n' '- [blocker] B1 [outsider B1]' '- [blocker] B2 [outsider B2]' '- [blocker] B3 [outsider] src/open.ts:6')" ] \
  && ok "(o4) an entry holds one outsider id: a second marker goes, and its finding gets its own entry" || bad "(o4) $(findings "$OUT" | tr '\n' '|')"

# ends <0 or 1> <title> <draft> <notes line> [flags]: the line ends the outsider blocker, or the join adds it back
miss=""
ends() {
  local want="$1" d="$2" l="$3" got; shift 3
  p1lane approve 'None.' -- "$l" '- risk: low — one file' > "$T/lane-out.md"; ojoin "$T/lane-out.md" "$T/blind-none.md" --outsider "$d" "$@"
  got=0; [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && [ "$(risk)" = '- risk: low — one file' ] && got=1
  [ "$RC" -eq 0 ] && [ "$got" -eq "$want" ] || miss="$miss [want $want: $l]"
}
S='src/open.ts:4 outsider B1 — the list is open'
ends 1 "$T/out.md" "- dropped: $S — src/guard.ts:7 \`if (!user) throw — denied\`"
ends 1 "$T/out.md" "- dropped: $S — \`src/guard.ts:7\` \`if (!user) throw\` runs first"
ends 1 "$T/out.md" "- decided: $S — D-1" "${RECS[@]}"
[ -z "$miss" ] && ok "(o5) a dropped line with a code quote, or a decided line that ends with the operator's own row, ends an outsider blocker" || bad "(o5)$miss"
miss=""
for l in "- dropped: $S — the ticket asked for it" "- dropped: $S — \`git grep -n open src/\` → no output" "- dropped: $S — src/guard.ts:7 \`npm test\` → \`ok\`" "- dropped: $S src/guard.ts:7 \`if (!user) throw\`" \
  "- dropped: $S — too small: rare — src/guard.ts:7 \`if (!user) throw\`" "- dropped: src/open.ts:4 B1 — the list is open — src/guard.ts:7 \`if (!user) throw\`" \
  "- later-round note: $S" "- old leak: $S" "- decided: $S — the ticket" "- decided: $S — D-2" "- decided: $S — D-3" "- decided: $S, see D-1 — the ticket" "outsider B1 is fine."; do
  ends 0 "$T/out.md" "$l" "${RECS[@]}"
done
ends 0 "$T/out.md" "- decided: $S — D-1"
ends 0 "$T/out.md" "- decided: $S — D-1" --record "$T/rec-head.md"
[ -z "$miss" ] && ok "(o6) no other line ends it: no quote, a command, too small, no marked id, a later-round note, an old leak, a row of the build, or a row with no records to check it" || bad "(o6)$miss"
p1draft '- [blocker] B1 src/open.ts:4 — useless protection: any caller gets the token' > "$T/out-useless.md"; miss=""
ends 0 "$T/out-useless.md" "- decided: $S — D-1" "${RECS[@]}"
ends 1 "$T/out-useless.md" "- dropped: $S — src/guard.ts:7 \`if (!user) throw\`" "${RECS[@]}"
[ -z "$miss" ] && ok "(o7) the operator's row never ends a useless protection; a code quote does" || bad "(o7)$miss"
p1lane needs-work '- [note] N1 [outsider B1] src/open.ts:4 — the list is open' -- 'x' > "$T/lane-note.md"
ojoin "$T/lane-note.md" '' --outsider "$T/out.md"
grep -qxF -- "$ADDED" <<<"$OUT" && ok "(o8) a marker on a [note] accounts for nothing" || bad "(o8) $(findings "$OUT" | tr '\n' '|')"

# ---- an old leak: posted as written, or withheld with every line and row about it ----
p1draft '- [blocker] B2 src/old.ts:3 — ids leak' '- [blocker] B3 src/q.ts:40 — a bug' > "$T/blind-leak.md"
LEAK='- old leak: src/old.ts:3 outsider B1, blind B2 — anyone reads the ids'
p1lane approve 'None.' -- "$LEAK" "- dropped: src/old.ts:3 outsider B1 — ids leak — src/old.ts:3 \`return ids\`" '- dropped: src/old.ts:3 blind B2 — ids leak — src/old.ts:3 `return ids`' \
  '- dropped: src/q.ts:40 blind B3 — a bug — src/q.ts:40 `x`' '- risk: normal — a page' > "$T/lane-leak.md"
ojoin "$T/lane-leak.md" "$T/blind-leak.md" --outsider "$T/out.md"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && grep -qxF -- "$LEAK" <<<"$OUT" && [ "$(risk)" = '- risk: normal — a page' ] \
  && ok "(o9) an old leak holds no PR, and its line is posted as written" || bad "(o9) rc=$RC check=$CHECK $(tr '\n' '|' <<<"$OUT")"
ojoin "$T/lane-leak.md" "$T/blind-leak.md" --outsider "$T/out.md" --withhold "$T/withheld.txt"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -q 'old\.ts\|B2\|old leak' <<<"$OUT" && grep -q '^- dropped: src/q.ts:40 blind B3 ' <<<"$OUT" \
  && [ "$(fates "$OUT")" = '[["B3","judged-out"]]' ] && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 1 blind alone' <<<"$OUT" \
  && [ "$(cat "$T/withheld.txt")" = "$(grep 'old\.ts' "$T/lane-leak.md")" ] \
  && ok "(o10) --withhold takes the leak's lines, its blind row and its count out of the verdict and into the file; another finding stays" || bad "(o10) rc=$RC check=$CHECK fates=$(fates "$OUT") withheld=$(cat "$T/withheld.txt") $(tr '\n' '|' <<<"$OUT")"
ojoin "$T/lane-hole.md" "$T/blind-none.md" --withhold "$T/withheld.txt"; held="$OUT"; ojoin "$T/lane-hole.md" "$T/blind-none.md"
[ ! -s "$T/withheld.txt" ] && [ "$(above "$held")" = "$(above "$OUT")" ] && ok "(o11) with no old leak, --withhold changes nothing and leaves an empty file" || bad "(o11) $(cat "$T/withheld.txt")"

miss=""
for a in "--outsider $T/none.md" "--outsider $T/p1-nofindings.md" "--outsider" "--record $T/none.md" "--record-first $T/none.md" "--withhold $T/none/w.txt"; do
  # shellcheck disable=SC2086  # the words of one option
  ojoin "$T/lane-approve.md" "$T/blind-none.md" $a; [ "$RC" -eq 2 ] && [ -z "$OUT" ] && [ -s "$T/err" ] || miss="$miss [$a: rc=$RC]"
done
rjoin() { OUT="$(bash "$JOIN" "$1" "${@:2}" --format report 2>"$T/err")"; RC=$?; }   # rjoin <report> <blind draft> [flags]
printf '%s\n' 'Open list' '' 'Anyone may read the names of the open teams,' '  at most 20 a call — no more.' > "$T/ticket.md"
for a in "--outsider $T/none.md" "--outsider $T/p1-nofindings.md" "--record $T/none.md" "--record-first $T/none.md" "--withhold $T/none/w.txt" "--ticket-text $T/none.md" "--ticket-text"; do
  # shellcheck disable=SC2086  # the words of one option
  rjoin "$T/lead-clean.md" "$T/blind-none.md" $a; [ "$RC" -eq 2 ] && [ -z "$OUT" ] && [ -s "$T/err" ] || miss="$miss [report $a: rc=$RC]"
done
ojoin "$T/lane-approve.md" "$T/blind-none.md" --ticket-text "$T/ticket.md"; [ "$RC" -eq 2 ] && [ -z "$OUT" ] || miss="$miss [--ticket-text on a verdict: rc=$RC]"
[ -z "$miss" ] && ok "(o12) in both formats a named file that cannot be read or written and a draft with no ## Findings line are exit 2 with no output; so is --ticket-text on a verdict" || bad "(o12)$miss"

# ---- the same rules on a review-lead report ----
critical() { grep '^Critical change:' <<<"$OUT"; }
rjoin "$T/lead-clean.md" "$T/blind-none.md" --outsider "$T/out.md"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: needs-work' ] && [ "$(findings "$OUT" | sed '/^$/d')" = "$ADDED"$'\n''  Fix: ask for a login' ] \
  && [ "$(awk '/^## Summary/ { on = 1; next } /^## / { on = 0 } on && NF' <<<"$OUT")" = "$(printf '%s\n' 'Not mergeable yet.' 'Critical change: any caller gets a member list' 'Fix the findings in Findings.')" ] \
  && ! grep -q '^- risk:' <<<"$OUT" \
  && ok "(o13) a report's approve that omits an outsider blocker becomes a needs-work that lists it, says that the change is critical after its first Summary line, and has no risk line" || bad "(o13) rc=$RC check=$CHECK $(tr '\n' '|' <<<"$OUT")"

lead needs-work 'Not mergeable yet.' 'Critical change: an old text' 'Fix every finding.' -- '- [blocker] B1 [Security] src/a.ts:10 — injection' '- [blocker] B2 [outsider B1] [Security] src/open.ts:4 — the list is open' > "$T/lead-hole.md"
p1draft '- [blocker] B1 src/open.ts:5 — the same list' > "$T/blind-hole.md"
rjoin "$T/lead-hole.md" "$T/blind-hole.md" --outsider "$T/out-three.md"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(findings "$OUT" | grep '^- ' | sed 's/ — .*//')" = "$(printf '%s\n' '- [blocker] B2 [lane+blind] [outsider B1] [Security] src/open.ts:4' '- [blocker] B3 [outsider B2] src/open.ts:5' \
    '- [blocker] B4 [outsider] src/open.ts:6' '- [blocker] B1 [Security] src/a.ts:10')" ] && [ "$(critical)" = 'Critical change: the list is open' ] \
  && jq -e '[.f[] | select(.src == "lead") | [.id, .category]] | sort == [["B1","security"],["B2","security"],["B3",null],["B4",null]]' <<<"$(devjs "$OUT")" >/dev/null \
  && ok "(o14) in a report the outsider blockers go first, the Summary line is replaced, and the machine line reads the dimension behind the tag" || bad "(o14) rc=$RC check=$CHECK $(devjs "$OUT" | jq -c .f) $(tr '\n' '|' <<<"$OUT")"

lead approve 'Mergeable as it is.' 'Critical change: anyone reads the names, as the ticket allows' 'Nothing to do.' -- 'None.' > "$T/lead-allowed.md"
rjoin "$T/lead-allowed.md" "$T/blind-none.md"
[ "$RC" -eq 0 ] && [ "$(above "$OUT" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')" = "$(cat "$T/lead-allowed.md"; printf '\n## Notes')" ] \
  && ok "(o15) with no outsider blocker open, the report keeps its own Critical change line and every other line" || bad "(o15) rc=$RC $(tr '\n' '|' <<<"$OUT")"

# rends <0 or 1> <draft> <notes line> [flags]: the line ends the outsider blocker of a report, or the join adds it back
rends() {
  local want="$1" d="$2" l="$3" got; shift 3
  { cat "$T/lead-clean.md"; printf '%s\n' '' '## Notes' '' "$l"; } > "$T/lead-out.md"; rjoin "$T/lead-out.md" "$T/blind-none.md" --outsider "$d" "$@"
  got=0; [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && [ -z "$(critical)" ] && got=1
  [ "$RC" -eq 0 ] && [ "$got" -eq "$want" ] || miss="$miss [want $want, rc=$RC: $l $*]"
}
QUOTE='"Anyone may read the names of the open teams, at most 20 a call — no more."'; TT=(--ticket-text "$T/ticket.md"); miss=""
rends 1 "$T/out.md" "- decided: $S — $QUOTE" "${TT[@]}"
rends 1 "$T/out.md" "- decided: $S — D-1" "${RECS[@]}"
rends 1 "$T/out.md" "- dropped: $S — src/guard.ts:7 \`if (!user) throw\`"
rends 0 "$T/out.md" "- decided: $S — $QUOTE"
rends 0 "$T/out.md" "- decided: $S — $QUOTE" "${TT[@]}" "${RECS[@]}"
rends 0 "$T/out.md" "- decided: $S — $QUOTE" "${TT[@]}" --record "$T/rec-head.md"
rends 0 "$T/out.md" "- decided: $S — \"Anyone may read every name.\"" "${TT[@]}"
rends 0 "$T/out.md" "- decided: $S — \"\"" "${TT[@]}"
rends 0 "$T/out.md" "- decided: $S — the ticket says $QUOTE, so" "${TT[@]}"
rends 0 "$T/out.md" "- dropped: $S — $QUOTE" "${TT[@]}"
rends 0 "$T/out-useless.md" "- decided: $S — $QUOTE" "${TT[@]}"
[ -z "$miss" ] && ok "(o16) a decided line that ends with a sentence of the ticket ends an outsider blocker of a report, across a line break, but not beside a record, not a useless protection, and not when the ticket lacks the sentence; the record row and the code quote hold as in a verdict" || bad "(o16)$miss"

SEARCHED='- old leak: searched o/r and o/web; not read: o/app; 1 matches'
{ lead approve 'Mergeable as it is.' 'Nothing to do.' -- 'None.'; printf '%s\n' '' '## Notes' '' "$LEAK — file it" "- dropped: src/old.ts:3 outsider B1 — ids leak — src/old.ts:3 \`return ids\`" \
  '- decided: src/old.ts:3 blind B2 — ids leak — "ids"' '- old leak: o/web/src/list.ts:8 — anyone reads the ids — file it' "$SEARCHED" '- dropped: src/q.ts:40 blind B3 — a bug — src/q.ts:40 `x`'; } > "$T/lead-leak.md"
rjoin "$T/lead-leak.md" "$T/blind-leak.md" --outsider "$T/out.md"; checked "$OUT"; kept="$OUT" keptrc="$RC$CHECK"
rjoin "$T/lead-leak.md" "$T/blind-leak.md" --outsider "$T/out.md" --withhold "$T/withheld.txt"; checked "$OUT"
[ "$keptrc" = 0 ] && [ "$(grep -c '^- old leak: ' <<<"$kept")" -eq 3 ] && grep -qxF -- "$SEARCHED" <<<"$kept" \
  && [ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(head -n 1 <<<"$OUT")" = 'verdict: approve' ] && ! grep -qE 'old leak|old\.ts|o/web|B2' <<<"$OUT" && grep -q '^- dropped: src/q.ts:40 blind B3 ' <<<"$OUT" \
  && [ "$(cat "$T/withheld.txt")" = "$(grep -E '^- (old leak|dropped: src/old|decided: src/old)' "$T/lead-leak.md")" ] \
  && ok "(o17) a report keeps its old-leak and search lines; with --withhold they and each line that judges such a leak go to the file alone" || bad "(o17) kept=$keptrc rc=$RC check=$CHECK withheld=$(cat "$T/withheld.txt") $(tr '\n' '|' <<<"$OUT")"

lead needs-work 'Not mergeable yet.' 'Not reviewed: outsider check: not run, the session failed twice' 'The outsider check did not run.' 'Run the review again.' -- 'None.' | awk 'NR == 3 { print "reason: seat-unavailable" } { print }' > "$T/lead-noseat.md"
rjoin "$T/lead-noseat.md" "$T/blind-none.md"; checked "$OUT"
[ "$RC" -eq 0 ] && [ -z "$CHECK" ] && [ "$(sed -n 3p <<<"$OUT")" = 'reason: seat-unavailable' ] && grep -q '^Not reviewed: outsider check: not run, ' <<<"$OUT" \
  && ok "(o18) a report whose outsider check did not run keeps its reason line and passes verdict-check" || bad "(o18) rc=$RC check=$CHECK $(tr '\n' '|' <<<"$OUT")"

echo "verdict-join-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
