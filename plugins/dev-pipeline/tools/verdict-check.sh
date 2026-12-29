#!/usr/bin/env bash
# verdict-check.sh — a review verdict binds only when its own comment backs it. Every path that sets
# `second-shift/review` calls it: run.sh on the body it bound, and the manual /dev-pipeline:review on its draft and
# again, through post-review-status.sh, on the posted body. review-lead checks its report with it too.
#
# Usage:
#   verdict-check.sh <body-file>
#
# The checker reads the body alone. It fails a `## Summary` of more than 8 non-blank lines, a `## Notes` of 150 words
# or more, a `[note]` finding of more than 4 lines, and the line `Knowledge-base contributions: none`. The Notes count
# leaves out the knowledge-base block (from its lead line to the end of the section), the later-round notes
# (`- later-round note: <file:line> — <defect>`, a new note on code a later review found unchanged), the departure,
# decided and dropped lines (`- departed: `, `- decided: `, `- dropped: `), frame-compare's held-back lines
# (`- held back: `), the old-leak lines (`- old leak: `), the risk line (`- risk: `), the criterion lines (`- criterion: `), the resolved fold and the lines the join
# writes: `Joined review:`, `lane vs blind:` and the hidden `<!-- plain-vs-lane: … -->` line.
#
# A later review lists what it saw resolved in `## Notes`: `<details><summary><n> resolved</summary>`, the
# `- resolved: <file:line> — <defect> — <how>` lines, then `</details>`. Every resolved line sits in that fold, a fold
# holds at least one, <n> equals their number, and the fold closes. An empty `## Findings` beside resolved lines holds
# `None open. <n> resolved, listed in ## Notes.` with the same <n>, never `None.`. Where the fold sits is not checked:
# the join writes its own lines after it.
#
# The body has these parts, in this order and nothing else (the grammar run.sh's review prompt and
# review/SKILL.md state):
#   line 1 `verdict: approve|needs-work`, line 2 `reviewed: <40-hex sha>`, an optional line 3
#   `reason: render-unavailable|ticket-unreadable|seat-unavailable|frames-unlocatable`, then the
#   `reviewed-by: second-shift ...` line;
#   `## Summary`: its first line is `Mergeable as it is.` on an approve or `Not mergeable yet.` on a needs-work,
#   and it holds no table;
#   `## Findings`: each finding starts `- [blocker] B<n> ` or `- [note] N<n> `, continuation lines are
#   indented two or more spaces, and a section with no findings holds the single line `None.` or `None open.`; the
#   rest of a finding's line is free text, and no finding id appears twice;
#   `## Panel` (optional, not parsed: earlier verdicts carry one) and `## Notes` (optional, free prose).
# A `## Decision record rows` section fails: a verdict scores no record row. `Ready to merge?` anywhere fails. Every
# finding gates, a [note] the same as a [blocker]: an approve has no finding and no reason line; a needs-work has a
# finding or a reason line.
#
# Exit: 0 the body passes · 1 it breaks a rule (stdout: one line per failure, every one of them, each
# starting with the rule's stable name) · 2 usage, or the file cannot be read (nothing is evaluated).
set -uo pipefail

[ $# -eq 1 ] || { echo "usage: verdict-check.sh <body-file>" >&2; exit 2; }
[ -f "$1" ] && [ -r "$1" ] || { echo "verdict-check: cannot read $1 — nothing evaluated" >&2; exit 2; }

# shellcheck disable=SC2016  # an awk program, not shell
prog='
function fail(rule, detail) { if (detail != "") rule = rule ": " detail; if (!(rule in said)) { said[rule] = 1; print rule }; bad = 1 }
function cut(s) { return length(s) > 80 ? substr(s, 1, 77) "..." : s }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
BEGIN {
  order["## Summary"] = 1; order["## Findings"] = 2; order["## Panel"] = 3; order["## Notes"] = 4
  sec = 0; last = 0; infind = 0
}
function endnote() { if (notelines > 4) fail("note longer than four lines", noteid " has " notelines " lines"); notelines = 0 }
{ sub(/\r$/, "") }
/Ready to merge\?/ { fail("Ready to merge? in the body", "line " NR) }
/^[ \t]*Knowledge-base contributions: none[ \t]*$/ { fail("Knowledge-base contributions: none in the body", "line " NR ": leave the block out when it has no proposal") }
NR == 1 { if ($0 ~ /^verdict: (approve|needs-work)$/) v = substr($0, 10); else fail("line 1 is not a verdict line", cut($0)); next }
NR == 2 { if (!($0 ~ /^reviewed: [0-9a-f]+$/ && length($0) == 50)) fail("line 2 is not a reviewed line", cut($0)); next }
NR == 3 && $0 ~ /^reason: (render-unavailable|ticket-unreadable|seat-unavailable|frames-unlocatable)$/ { reason = substr($0, 9); next }
(NR == 3 || (NR == 4 && reason != "")) && /^reviewed-by: second-shift / { by = 1; next }
/^## / {
  endnote()
  h = $0; sub(/[ \t]+$/, "", h)
  if (h == "## Decision record rows") { fail("Decision record rows in the verdict", "a verdict scores no record row"); seen[h] = 1; sec = -1; next }
  if (!(h in order)) { fail("unknown section", h); sec = -1; next }
  if (h in seen) { fail("section repeated", h); sec = -1; next }
  seen[h] = 1
  if (order[h] < last) fail("section out of order", h)
  last = order[h]; sec = order[h]; next
}
sec == 0 { if ($0 !~ /^[ \t]*$/) fail("text outside a section", "line " NR ": " cut($0)); next }
sec == 1 {
  if ($0 ~ /^[ \t]*$/) next
  slines++
  if (sfirst == "") sfirst = trim($0)
  if ($0 ~ /^[ \t]*\|/) fail("Summary not in the grammar", "line " NR ": a Summary holds no table")
  next
}
sec == 2 {
  if ($0 ~ /^[ \t]*$/) next
  if ($0 == "None.") { nones++; bare++; next }
  if ($0 ~ /^None open\. [0-9]+ resolved, listed in ## Notes\.$/) { nones++; split($0, ow, " "); nopen = ow[3] + 0; hasopen = 1; next }
  if (match($0, /^- \[(blocker|note)\] [BN][0-9]+ /)) {
    fid = substr($0, 1, RLENGTH - 1); sub(/^.* /, "", fid)
    if (fid in fids) fail("finding id repeated", fid); fids[fid] = 1
  }
  if ($0 ~ /^- \[blocker\] B[0-9]+ /) { endnote(); blockers++; finds++; infind = 1; next }
  if ($0 ~ /^- \[note\] N[0-9]+ /) { endnote(); finds++; infind = 1; notelines = 1; noteid = fid; next }
  if (infind && $0 ~ /^  /) { if (notelines) notelines++; next }
  fail("Findings not in the grammar", "line " NR ": " cut($0)); next
}
sec == 4 {
  if ($0 ~ /^<details><summary>[0-9]+ resolved<\/summary>$/) { rfold++; inres = 1; rsumn = $0; gsub(/[^0-9]/, "", rsumn); rsumn += 0; next }
  if (inres && $0 == "</details>") { inres = 0; next }
  if ($0 ~ /^- resolved: /) { nres++; if (!inres) rout++; next }
  if ($0 ~ /^(### )?Knowledge-base contributions/) kb = 1
  if (kb || $0 ~ /^(<!-- plain-vs-lane: |Joined review: |lane vs blind: |- risk: |- criterion: |- later-round note: |- departed: |- decided: |- dropped: |- held back: |- old leak: )/) next
  nwords += NF; next
}
END {
  endnote()
  if (slines > 8) fail("Summary longer than eight lines", slines " non-blank lines")
  if (nwords >= 150) fail("Notes of 150 words or more", nwords " words, not counting the knowledge-base block, the risk line, the criterion lines, the later-round notes, the departed, decided, dropped, held-back and old-leak lines, the resolved fold and the join lines")
  if (bare && nres) fail("None. beside resolved lines", "an empty ## Findings holds None open. " nres " resolved, listed in ## Notes.")
  if (hasopen && nopen == 0) fail("None open. line counts no resolved line", "an empty ## Findings with no resolved line holds None.")
  else if (hasopen && nopen != nres) fail("resolved count differs from the resolved lines", "## Findings says " nopen ", ## Notes has " nres)
  if (rout) fail("resolved line outside the resolved fold", rout " line(s)")
  if (rfold && nres == 0) fail("resolved fold with no resolved line")
  else if (rfold && rsumn != nres) fail("resolved count differs from the resolved lines", "the fold summary says " rsumn ", ## Notes has " nres)
  if (inres) fail("resolved fold not closed", "no </details> line after the resolved lines")
  if (!by) fail("missing reviewed-by line", "line 3, or line 4 after a reason line")
  if (!("## Summary" in seen)) fail("missing section", "## Summary")
  if (NR < 2) fail("line 2 is not a reviewed line", "the body has fewer than two lines")
  if (!("## Findings" in seen)) fail("missing section", "## Findings")
  else if (nones + finds == 0) fail("Findings not in the grammar", "an empty section holds the single line None.")
  else if (nones > 0 && (finds > 0 || nones > 1)) fail("Findings not in the grammar", "None. is the only line of a section with no findings")
  if (v == "approve") {
    if (blockers > 0) fail("approve with a blocker", blockers " [blocker] line(s)")
    if (finds > blockers) fail("approve with a note", finds - blockers " [note] line(s)")
    if (reason != "") fail("approve with reason: " reason)
  }
  if (v == "needs-work" && reason == "" && finds == 0) fail("needs-work with no finding")
  if ("## Summary" in seen) {
    want = (v == "approve") ? "Mergeable as it is." : "Not mergeable yet."
    if (sfirst != want) fail("Summary line 1 does not match the verdict", "want " want)
  }
  exit bad
}'
awk "$prog" "$1"
