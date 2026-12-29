#!/usr/bin/env bash
# verdict-check-selftest.sh — behavioral selftest for tools/verdict-check.sh.
#
# INVARIANTS GUARDED: a real PR's two verdicts as posted are rejected (round 1 names "needs-work with no finding" and
# its rows section, round 2 "Findings not in the grammar"); each rule passes and fails; a [note] gates like a
# [blocker]; a needs-work with any of the four line-3 reasons passes; a `## Decision record rows` section fails, so an
# old verdict with a rows table fails a re-check; a review-lead section of the old report or an approve with a finding
# fails; a Summary over 8 lines, Notes of 150 words, a note over 4 lines and the none contributions line fail, and each
# limit passes; later-round notes and the departed, decided, dropped and held-back lines are not counted in the Notes words, and
# the same words as prose are. An empty Findings beside resolved lines says `None open. <n> resolved`; both counts must
# equal the resolved lines, which sit in a fold and are not counted in the Notes words. Every failed rule is printed,
# not only the first. Any argument count but one is usage, and an unreadable body is exit 2. The run.sh wiring is a
# scenario case in skills/run/run-verdict-selftest.sh.
#
# Operator-safe: no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/verdict-check.sh"
FX="$HERE/verdict-check-fixtures"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/verdict-check-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

SHA=0123456789abcdef0123456789abcdef01234567
BY='reviewed-by: second-shift run 20261106T182105Z-40385 (v17.13.0)'

# check <name> <body> -> $RC, $OUT; the body is printf %s'd, so pass real newlines
check() { printf '%s\n' "$2" > "$T/$1.md"; OUT="$(bash "$TOOL" "$T/$1.md" 2>"$T/$1.err")"; RC=$?; }
# body <verdict> <findings> [extra after findings]: the head lines, a Summary whose first line matches the verdict
body() {
  local s='Mergeable as it is.\nNothing to do.'; [ "$1" = approve ] || s='Not mergeable yet.\nFix every finding.'
  printf "verdict: %s\nreviewed: %s\n%s\n\n## Summary\n\n$s\n\n## Findings\n\n%s\n%s" "$1" "$SHA" "$BY" "$2" "${3:-}"
}
# summ <verdict> <summary lines> <findings> [extra]: the same with the Summary given
summ() { printf 'verdict: %s\nreviewed: %s\n%s\n\n## Summary\n\n%s\n\n## Findings\n\n%s\n%s' "$1" "$SHA" "$BY" "$2" "$3" "${4:-}"; }
has() { grep -qF -- "$1" <<<"$OUT"; }
passes() { [ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "$1" || bad "$1: rc=$RC out=$(tr '\n' '|' <<<"$OUT")"; }
fails_with() { [ "$RC" -eq 1 ] && has "$2" && ok "$1" || bad "$1: rc=$RC, wanted '$2', out=$(tr '\n' '|' <<<"$OUT")"; }

echo "== verdict-check.sh =="

# ---- (ac1) a real PR's verdicts as posted ----
OUT="$(bash "$TOOL" "$FX/pr983-round1.md")"; RC=$?
fails_with "(ac1) round 1 (needs-work on one Warning) is rejected" "needs-work with no finding"
has "Decision record rows in the verdict" && has "unknown section: ## review-lead" && has "Ready to merge? in the body" \
  && ok "(ac1) round 1 also names its rows section, its extra sections and 'Ready to merge?'" || bad "(ac1) round 1: $(tr '\n' '|' <<<"$OUT")"
OUT="$(bash "$TOOL" "$FX/pr983-round2.md")"; RC=$?
fails_with "(ac1) round 2 (approve beside a must-fix Warning) is rejected" "Findings not in the grammar"

# ---- each rule passing ----
check approve "$(body approve 'None.')"
passes "(v1) a consistent approve passes: no finding"
check nw-blocker "$(body needs-work $'- [blocker] B1 fix this before merge\n- [note] N1 and fix this too')"
passes "(v2) a needs-work with a [blocker] passes"
check nw-notes-only "$(body needs-work $'- [note] N1 src/a.ts:3 — the helper repeats the repo\x27s unit constant\n  continued on an indented line\n  Fix: use the constant\n\n- [note] N2 src/b.ts:9 — a second convention break')"
passes "(v2) a needs-work whose only findings are notes passes: a note gates, continuation lines indented"
for r in render-unavailable ticket-unreadable seat-unavailable frames-unlocatable; do
  check "reason-$r" "$(printf 'verdict: needs-work\nreviewed: %s\nreason: %s\n%s\n\n## Summary\n\nNot mergeable yet.\n\n## Findings\n\nNone.' "$SHA" "$r" "$BY")"
  passes "(v4) a $r needs-work passes with no finding"
  check "approve-$r" "$(printf 'verdict: approve\nreviewed: %s\nreason: %s\n%s\n\n## Summary\n\nMergeable as it is.\n\n## Findings\n\nNone.' "$SHA" "$r" "$BY")"
  fails_with "(f3) an approve carrying reason: $r" "approve with reason: $r"
done
check reason-other "$(printf 'verdict: needs-work\nreviewed: %s\nreason: reviewer-busy\n%s\n\n## Summary\n\nNot mergeable yet.\n\n## Findings\n\nNone.' "$SHA" "$BY")"
fails_with "(f3) a line 3 reason outside the grammar is text outside a section" "text outside a section: line 3: reason: reviewer-busy"
check by-first "$(printf 'verdict: needs-work\nreviewed: %s\n%s\nreason: ticket-unreadable\n\n## Summary\n\nNot mergeable yet.\n\n## Findings\n\nNone.' "$SHA" "$BY")"
fails_with "(by3) a reason line after the reviewed-by line is text outside a section" "text outside a section: line 4: reason: ticket-unreadable"
check new-form "$(body needs-work $'- [blocker] B1 src/a.ts:3 — the retry loops forever\n  Scenario: a 409 from the store → the worker never exits\n  Fix: stop after three tries\n- [blocker] B2 [design-faithful-reviewer] src/b.tsx:9 — a raw hex color\n  Scenario: the dark theme → the text is unreadable\n  Fix: use the text token')"
passes "(v2) a needs-work in the session's finding form, a dispatched reviewer's finding included, passes"
check panel-notes "$(body approve 'None.' $'\n## Panel\n\n| Reviewer | Verdict |\n| --- | --- |\n| Scope | Pass |\n\n## Notes\n\nrevised after reading the account of the build: nothing changed.\n- [blocker] B9 quoted in prose, not a finding\n### a sub-heading is prose too')"
passes "(v5) ## Panel and ## Notes are optional and unparsed; a [blocker] line in Notes counts for nothing"
check crlf "$(body approve 'None.' | awk '{ printf "%s\r\n", $0 }')"
passes "(v6) a CRLF body passes"
check lead-nw "$(body needs-work $'- [blocker] B1 [Security] src/a.ts:3 — the token leaks into the log\n  Scenario: a failed login → the token is in the log\n  Fix: redact it\n- [note] N1 [blind] src/b.ts:9 — the helper repeats a constant\n  Fix: use the constant' $'\n## Notes\n\nlane vs blind: 0 agreed, 0 rated differently, 1 lane alone, 1 blind alone; blind flipped the verdict\n<!-- plain-vs-lane: {"v":6} -->')"
passes "(v8) a review-lead needs-work with a blocker, a [blind] note and the join's lines passes"

# ---- each rule failing ----
check approve-blocker "$(body approve '- [blocker] B1 must change before merge')"
fails_with "(f1) an approve with a [blocker]" "approve with a blocker"
check approve-note "$(body approve $'- [note] N1 src/a.ts:3 — the helper repeats the repo\x27s unit constant\n  Fix: use the constant\n- [note] N2 src/b.ts:9 — a second one')"
fails_with "(f1) an approve with a [note]" "approve with a note: 2 [note] line(s)"
check nw-none "$(body needs-work 'None.')"
fails_with "(f4) a needs-work with nothing to fix" "needs-work with no finding"
check rows "$(summ approve $'Mergeable as it is.\nNothing to do.' 'None.' | awk '/^## Findings$/ { print "## Decision record rows"; print ""; print "| Row | Score | Evidence |"; print "| --- | --- | --- |"; print "| D-1 | honored | x |"; print "" } { print }')"
fails_with "(f5) a verdict with a ## Decision record rows section" "Decision record rows in the verdict"
check rows-folded "$(summ approve $'Mergeable as it is.\nNothing to do.' 'None.' | awk '/^## Findings$/ { print "## Decision record rows"; print ""; print "<details><summary>1 rows: 1 honored</summary>"; print ""; print "| Row | Score | Evidence |"; print "| --- | --- | --- |"; print "| D-1 | honored | x |"; print "</details>"; print "" } { print }')"
fails_with "(f5) a folded rows table fails the same way, so an old verdict fails a re-check" "Decision record rows in the verdict"
! has "unknown section" && ! has "text outside a section" && ok "(f5) the rows section is one failed rule, its table lines are not graded" || bad "(f5) out=$(tr '\n' '|' <<<"$OUT")"
check s-line1 "$(summ needs-work $'Mergeable as it is.\nFix B1.' '- [blocker] B1 a thing to fix')"
fails_with "(s3) a needs-work whose Summary says mergeable" "Summary line 1 does not match the verdict: want Not mergeable yet."
check s-table "$(summ approve $'Mergeable as it is.\n| a | b |' 'None.')"
fails_with "(s4) a table in the Summary" "Summary not in the grammar"
check s-order "$(printf 'verdict: approve\nreviewed: %s\n%s\n\n## Findings\n\nNone.\n\n## Summary\n\nMergeable as it is.' "$SHA" "$BY")"
fails_with "(s5) a Summary after the findings" "section out of order: ## Summary"
check findings-prose "$(body approve $'No blockers.\n\n**W1 — Warning:** fix the description.')"
fails_with "(f12) findings outside the grammar" "Findings not in the grammar: line 12: No blockers."
check findings-unindented "$(body needs-work $'- [blocker] B1 a\none space is not a continuation')"
fails_with "(f12) a continuation line indented under two spaces" "Findings not in the grammar: line 13: one space is not a continuation"
check findings-wrong-id "$(body needs-work $'- [blocker] N1 a blocker numbered as a note\n- [blocker] B2 real')"
fails_with "(f12) a [blocker] numbered N<n>" "Findings not in the grammar: line 12: - [blocker] N1"
check none-beside "$(body needs-work $'None.\n- [blocker] B1 a')"
fails_with "(f13) None. beside a finding" "Findings not in the grammar: None. is the only line"
check dup-id "$(body needs-work $'- [blocker] B1 src/a.ts:3 — one\n- [blocker] B1 src/b.ts:9 — two\n- [note] N1 x\n- [note] N2 y')"
fails_with "(id1) two findings sharing an id" "finding id repeated: B1"
! has "finding id repeated: N" && ok "(id1) distinct note ids are not flagged" || bad "(id1) out=$(tr '\n' '|' <<<"$OUT")"
check dev-block "$(body approve 'None.' $'\n## Notes\n\n<details><summary>dev: lane vs plain</summary>\n\n- Lane-only: B7 src/a.ts:3\n- [blocker] B1 a finding-shaped line inside the block\n\n<!-- plain-vs-lane: {"flipped":false} -->\n\n</details>')"
passes "(dv1) a folded dev block under ## Notes is prose: its finding-shaped lines are not graded"
check empty-findings "$(body approve '')"
fails_with "(f13) an empty Findings section" "Findings not in the grammar: an empty section holds the single line None."
check rtm "$(body approve 'None.' $'\n## Notes\n\n**Ready to merge?** Yes.')"
fails_with "(f14) 'Ready to merge?' anywhere, Notes included" "Ready to merge? in the body"
check unknown-sec "$(body approve 'None.' $'\n## Process notes\n\nprose')"
fails_with "(f15) a section outside the grammar" "unknown section: ## Process notes"
check repeated "$(body approve 'None.' $'\n## Findings\n\nNone.')"
fails_with "(f16) a section repeated" "section repeated: ## Findings"
check missing "$(printf 'verdict: approve\nreviewed: %s\n%s\n\n## Summary\n\nMergeable as it is.' "$SHA" "$BY")"
fails_with "(f17) no ## Findings" "missing section: ## Findings"
check outside "$(printf 'verdict: approve\nreviewed: %s\n%s\nSummary: fine.\n\n## Summary\n\nMergeable as it is.\n\n## Findings\n\nNone.' "$SHA" "$BY")"
fails_with "(f18) text before the first section" "text outside a section: line 4: Summary: fine."
check line1 "$(body 'approve with notes' 'None.')"
fails_with "(f19) line 1 not a verdict line" "line 1 is not a verdict line"
check line2 "$(body approve 'None.' | sed "2s/.*/reviewed: ${SHA:0:12}/")"
fails_with "(f19) line 2 names a short sha" "line 2 is not a reviewed line"
check old-report "$(printf 'verdict: approve\nreviewed: %s\n%s\n\n## Summary\n\nMergeable as it is.\n\n## Strengths\n\n- tidy\n\n## Findings\n\nNone.\n\n## Suggestions (consider)\n\n- [Complexity] src/a.ts:21 — could be simpler\n\n## Verdicts\n\n| Reviewer | Verdict |\n\n## Notes\n\n**Ready to merge?** Yes' "$SHA" "$BY")"
fails_with "(nr3) a Strengths section" "unknown section: ## Strengths"
has "unknown section: ## Suggestions (consider)" && has "unknown section: ## Verdicts" && has "Ready to merge? in the body" \
  && ok "(nr3) a Suggestions section, a Verdicts section and a Ready to merge? line are each named" || bad "(nr3) out=$(tr '\n' '|' <<<"$OUT")"
check no-by "$(body approve 'None.' | sed 3d)"
fails_with "(nr5) a verdict with no reviewed-by line" "missing reviewed-by line"
check no-summary "$(printf 'verdict: approve\nreviewed: %s\n%s\n\n## Findings\n\nNone.' "$SHA" "$BY")"
fails_with "(nr5) a verdict with no ## Summary" "missing section: ## Summary"

# ---- the length limits and the none contributions line ----
lines_of() { seq "$1" | sed 's/^/Line /; s/$/./'; }
words() { printf 'word%.0s ' $(seq "$1"); }
check s-8 "$(summ approve "$(printf 'Mergeable as it is.\n%s' "$(lines_of 7)")" 'None.')"
passes "(l1) a Summary of eight non-blank lines passes"
check s-9 "$(summ approve "$(printf 'Mergeable as it is.\n%s' "$(lines_of 8)")" 'None.')"
fails_with "(l1) a Summary of nine non-blank lines" "Summary longer than eight lines: 9 non-blank lines"
JOIN_LINES=$'lane vs blind: 1 agreed, 0 rated differently, 0 lane alone, 0 blind alone\n<!-- plain-vs-lane: {"v":6,"f":[]} -->'
KB="Knowledge-base contributions:"$'\n'"- kb/auth.md — $(words 40)(change gap)"
N149="$(printf '### Process\n\n%s' "$(words 147)")"
check notes-149 "$(body approve 'None.' "$(printf '\n## Notes\n\n%s\n\nJoined review: the blind review returned no verdict, so this verdict is the lane review alone.\n%s\n\n%s' "$N149" "$KB" "$JOIN_LINES")")"
passes "(l2) a Notes section of 149 words passes; the knowledge-base block and the join lines are not counted"
check notes-150 "$(body approve 'None.' "$(printf '\n## Notes\n\n%s word\n\n%s' "$N149" "$JOIN_LINES")")"
fails_with "(l2) a Notes section of 150 words" "Notes of 150 words or more: 150 words"
LATER="$(printf -- '- later-round note: src/old.ts:%s — %s\n' 12 "$(words 30)" 40 "$(words 30)")"$'\n'"- later-round note: docs/guide.md:9 — $(words 30)(a finding on fix line docs/guide.md:7, demoted in round 3)"
LSUM=$'Mergeable as it is.\nRead the 3 later-round notes in ## Notes.'
check notes-later "$(summ approve "$LSUM" 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"$LATER"
passes "(l2) an approve whose Notes pass 150 words only through later-round notes, a demoted fix-line note included, passes: those lines are not counted"
check notes-later-prose "$(summ approve "$LSUM" 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"${LATER//- later-round note: /}"
fails_with "(l2) the same notes written as prose are counted" "Notes of 150 words or more"
# the review session's judgment lines: one per departed row, per decided behavior and per dropped finding
DECIDED="$(printf -- '- decided: src/a.ts:%s — %s— the ticket line "keep the retry"\n' 3 "$(words 30)" 9 "$(words 30)")"
DEPARTED="- departed: D-4 — $(words 20)— decided by the operator (user-answered)"
DROPPED="- dropped: blind B2 — $(words 20)— src/b.ts:4 returns before the loop"
check notes-decided "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"$DECIDED"
passes "(l4) a Notes section that decided lines take past 150 words passes: those lines are not counted"
check notes-decided-prose "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"${DECIDED//- decided: /}"
fails_with "(l4) the same words as prose are counted" "Notes of 150 words or more"
check notes-judged "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"$DEPARTED"$'\n'"$DROPPED"
passes "(l4) the departed and dropped lines are not counted either"
check notes-judged-prose "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"${DEPARTED#- departed: }"$'\n'"${DROPPED#- dropped: }"
fails_with "(l4) the departed and dropped words as prose are counted" "Notes of 150 words or more"
HELD="$(printf -- '- held back: 12:34 at %s px — padding 24 px in the frame, 16 px at the head — %s— follows default, node_modules/@mui/material/Card/Card.js:20\n' 375 "$(words 20)" 900 "$(words 20)" 1440 "$(words 20)")"
check notes-held "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"$HELD"
passes "(l5) a Design frames topic that held-back lines take past 150 words passes: those lines are not counted"
check notes-held-prose "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"${HELD//- held back: /}"
fails_with "(l5) the same held-back words as prose are counted" "Notes of 150 words or more"
check notes-risk "$(body approve 'None.')"$'\n\n## Notes\n\n- risk: high — '"$(words 20)"$'\n\n'"$N149"
passes "(l6) a risk line that takes the Notes past 150 words passes: it is not counted"
check notes-criterion "$(body approve 'None.')"$'\n\n## Notes\n\n'"$(printf -- '- criterion: item %s — %s— it would fail without the change\n' 1 "$(words 15)" 2 "$(words 15)")"$'\n\n'"$N149"
passes "(l8) criterion lines that take the Notes past 150 words pass: they are not counted"
check notes-old-leak "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n- old leak: src/a.ts:9 — '"$(words 20)"
passes "(l9) an old-leak line that takes the Notes past 150 words passes: it is not counted"
for tag in risk criterion 'later-round note' departed decided dropped 'held back' 'old leak'; do
  check notes-nospace "$(body approve 'None.')"$'\n\n## Notes\n\n'"$N149"$'\n\n'"- $tag:x"
  fails_with "(l7) a '- $tag:' line with no space after the colon is counted" "Notes of 150 words or more"
done

# ---- a later review lists the findings it saw resolved, in a fold in ## Notes ----
RL1="- resolved: src/a.ts:3 — the retry loops forever — fixed"
RL2="- resolved: untraced test-expectation change — a snapshot lost a line — rebuttal accepted: the ticket asks for it"
rfold() { printf '<details><summary>%s resolved</summary>\n\n%s\n</details>' "$1" "$2"; }
RES2="$(rfold 2 "$RL1"$'\n'"$RL2")"
OPEN2='None open. 2 resolved, listed in ## Notes.'
check rs-ok "$(body approve "$OPEN2" $'\n## Notes\n\nA process note.\n\n'"$RES2"$'\n\n'"$KB")"
passes "(rs1) an approve whose empty Findings says None open. 2 resolved, with two resolved lines in the fold, passes"
check rs-nw "$(body needs-work '- [blocker] B1 src/b.ts:9 — a new defect' $'\n## Notes\n\n'"$RES2")"
passes "(rs1) a needs-work with a finding and a resolved fold passes"
check rs-open3 "$(body approve 'None open. 3 resolved, listed in ## Notes.' $'\n## Notes\n\n'"$RES2")"
fails_with "(rs2) a None open. line that counts 3 beside two resolved lines" "resolved count differs from the resolved lines: ## Findings says 3, ## Notes has 2"
check rs-fold3 "$(body approve "$OPEN2" $'\n## Notes\n\n'"$(rfold 3 "$RL1"$'\n'"$RL2")")"
fails_with "(rs2) a fold summary that counts 3 beside two resolved lines" "resolved count differs from the resolved lines: the fold summary says 3, ## Notes has 2"
check rs-bare "$(body approve 'None.' $'\n## Notes\n\n'"$RES2")"
fails_with "(rs3) a bare None. beside resolved lines" "None. beside resolved lines"
check rs-nofold "$(body approve "$OPEN2" $'\n## Notes\n\n'"$RL1"$'\n'"$RL2")"
fails_with "(rs4) resolved lines with no fold" "resolved line outside the resolved fold: 2 line(s)"
check rs-empty "$(body approve 'None.' $'\n## Notes\n\n<details><summary>0 resolved</summary>\n\n</details>')"
fails_with "(rs5) a fold with no resolved line" "resolved fold with no resolved line"
check rs-open-fold "$(body approve "$OPEN2" $'\n## Notes\n\n<details><summary>2 resolved</summary>\n\n'"$RL1"$'\n'"$RL2"$'\n\n'"$KB")"
fails_with "(rs5) a resolved fold with no </details> line, which would hide the knowledge-base block and the join lines" "resolved fold not closed"
check rs-zero "$(body approve 'None open. 0 resolved, listed in ## Notes.')"
fails_with "(rs6) None open. 0 resolved" "None open. line counts no resolved line"
check rs-first "$(body approve 'None.' $'\n## Notes\n\nA process note.')"
passes "(rs7) a first-review approve with None. in an empty Findings and no resolved fold passes"
RLONG="$(for i in 1 2; do printf -- '- resolved: src/r.ts:%s — %s— fixed\n' "$i" "$(words 30)"; done)"
check rs-words "$(body approve "$OPEN2" "$(printf '\n## Notes\n\n%s\n\n%s' "$N149" "$(rfold 2 "$RLONG")")")"
passes "(rs8) an approve whose Notes pass 150 words only through the resolved lines and the two fold lines passes"
check rs-words-prose "$(body approve 'None.' "$(printf '\n## Notes\n\n%s\n\n%s' "$N149" "${RLONG//- resolved: /}")")"
fails_with "(rs8) the same lines written as prose are counted" "Notes of 150 words or more"
NOTE4=$'- [note] N1 src/a.ts:3 — the helper repeats a constant\n  Scenario: the constant changes → the helper keeps the old value\n  The repo keeps it in src/units.ts:1.\n  Fix: use the constant'
NOTE5="$NOTE4"$'\n  One line too many.'
BLOCKER6=$'- [blocker] B1 src/w.ts:40 — the retry loops forever\n  Scenario: a 409 → no exit\n  a\n  b\n  c\n  Fix: stop after three tries'
check note-4 "$(body needs-work "$BLOCKER6"$'\n'"$NOTE4"$'\n\n- [note] N2 src/b.ts:9 — a second one\n  Fix: fix it')"
passes "(l3) a note of four lines passes, and a blocker has no line limit"
check note-5 "$(body needs-work "$NOTE5"$'\n- [note] N2 src/b.ts:9 — a second one')"
fails_with "(l3) a note of five lines" "note longer than four lines: N1 has 5 lines"
! has "N2" && ok "(l3) the short note after it is not named" || bad "(l3) out=$(tr '\n' '|' <<<"$OUT")"
check note-5-last "$(body needs-work "$NOTE5")"
fails_with "(l3) a note of five lines, the last in the verdict" "note longer than four lines: N1 has 5 lines"
check kb-none "$(body approve 'None.' $'\n## Notes\n\nKnowledge-base contributions: none')"
fails_with "(kb1) the line Knowledge-base contributions: none" "Knowledge-base contributions: none in the body"
check kb-some "$(body approve 'None.' $'\n## Notes\n\n'"$KB")"
passes "(kb2) a contributions block with a proposal passes"

# ---- every failed rule is printed, not only the first ----
check many "$(summ approve $'Not mergeable yet.' $'- [blocker] B1 a\nprose' | sed 3d)"
[ "$RC" -eq 1 ] && [ "$(grep -c . <<<"$OUT")" -ge 4 ] && has "approve with a blocker" && has "missing reviewed-by line" \
  && has "Summary line 1 does not match the verdict" && has "Findings not in the grammar" \
  && ok "(m1) a body breaking four rules names all four" || bad "(m1) rc=$RC out=$(tr '\n' '|' <<<"$OUT")"

# ---- exit 2: nothing evaluated ----
check gone "$(body approve 'None.')"
OUT="$(bash "$TOOL" "$T/no-such-body.md" 2>"$T/e2")"; RC=$?
[ "$RC" -eq 2 ] && [ -z "$OUT" ] && grep -q 'cannot read' "$T/e2" && ok "(x2) a missing body: exit 2, no rule printed" || bad "(x2) rc=$RC out=$OUT"
OUT="$(bash "$TOOL" 2>/dev/null)"; RC=$?
[ "$RC" -eq 2 ] && ok "(x3) no argument is usage: exit 2" || bad "(x3) rc=$RC"
OUT="$(bash "$TOOL" "$T/gone.md" "$T/gone.md" "$T/gone.md" 2>"$T/e3")"; RC=$?
[ "$RC" -eq 2 ] && [ -z "$OUT" ] && grep -q '^usage: verdict-check.sh <body-file>$' "$T/e3" \
  && ok "(x3) the three-argument record form is usage: exit 2, nothing evaluated" || bad "(x3) three args: rc=$RC out=$OUT err=$(cat "$T/e3")"

echo "verdict-check-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
