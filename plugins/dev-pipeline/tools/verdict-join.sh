#!/usr/bin/env bash
# verdict-join.sh — joins a lane review's verdict draft with a plain review's into the one verdict a harness posts.
#
# Usage:
#   verdict-join.sh <lane-draft> <plain-draft or ''> [--why <why plain is missing>] [--format verdict|report]
#                   [--lane-cost <usd>] [--plain-cost <usd>] [--lane-wall <s>] [--plain-wall <s>] [--ticket true|false]
#                   [--pass1 <pass-1 draft>] [--changed <changed-lines.sh set>] [--demoted] [--telemetry <file>]
#                   [--outsider <outsider draft>] [--record <record at the head>] [--record-first <record at its first commit>]
#                   [--withhold <file>] [--ticket-text <file>, with --format report alone]
#
# --pass1 is required with --format verdict, the default, and optional with --format report. The join first adds back
# each pass-1 finding, blocker or note, that the lane draft does not account for. The draft accounts for one with a
# `[pass-1 <id>]` marker right after an open finding's id (one marker for each pass-1 finding it holds), or with
# `pass-1 <id>` before the first ` — ` of a `- dropped:`, `- decided:` or `- later-round note:` line in `## Notes`. An
# added finding keeps its own text, is tagged [pass-1] and takes the next free id. It turns an approve into a needs-work,
# and --changed never leaves it out. A finding with no id is always added; a `ticket-unavailable` note never is. From
# there on an added finding is a lane finding: the rules below, the counts and the machine line treat it as one.
#
# An outsider blocker is a lane blocker with `[outsider <id>]` or `[outsider]` after its id; `[pass-1 <id>]` markers may
# stand beside it in any order. After the pass-1 add-back, the join puts each one before every other blocker, each in its
# own entry, and writes the `- risk:` line as `critical` with the first one's defect as the reason, also when the draft
# has no such line. An entry holds one outsider id: a second marker goes, and its finding is added.
#
# --outsider names the draft of the session that answered the outsider questions. The join adds back each [blocker] of it
# that the lane draft does not account for, also on an unchanged line, as `[outsider <id>]`; a [note] of it never joins.
# Three things account for one: its marker on an open blocker; a `- dropped:` line that names `outsider <id>` before its
# first ` — ` and whose last ` — ` part is a path:line, then the code in backticks; and a `- decided:` line that names it
# and ends with the id of a record row that is the operator's own (record-changes.sh --operator-rows on --record-first and
# --record; without both files no row counts). A dropped line that says `too small`, a command as the quote, and any other
# line account for nothing. A decided line never ends a finding whose defect starts with `useless protection:`.
#
# --withhold is for a PR that anyone can read. The join writes each `- old leak:` line to that file and not to the
# verdict, and with it each other Notes line that names an id that the leak line names before its first ` — `
# (`outsider <id>`, `pass-1 <id>` or `blind <id>`). A blind finding that such a dropped, decided or later-round line
# judged is in no count and in no row of the machine line. The file is empty when nothing was withheld.
#
# --format report joins a review-lead report. The report is in the lane verdict grammar, so it is joined by the same
# rules; the format changes only the machine line's "tool", its rows' category, the wording of the Notes line when
# plain is missing, and two things about an outsider blocker. A report has no risk line: while such a blocker is open, the
# join writes `Critical change: <the first one's defect>` after the first `## Summary` line, in place of one that is
# there. And --ticket-text names a file with the ticket's own text, for a PR with no record: with neither --record nor
# --record-first, a decided line that ends with `— "<sentence>"` accounts for an outsider finding when the file holds that
# sentence, each run of whitespace read as one space. --ticket is accepted and read by nothing.
#
# The lane session judged the plain draft before it wrote its own: each plain finding it dropped has a
# `- dropped: <site> blind <id> — <the finding> — <the quote>` line in the lane's `## Notes`, and each it found
# decided by the ticket, a design frame or a human-decided record row a `- decided: <site> blind <id> — <the behavior> —
# <where>` line. A plain finding whose id such a line names as `blind <id>` before its first ` — ` is not added: its
# fate is judged-out or decided. That judgment wins over every pairing below. A site alone names no plain finding, so
# an unjudged plain finding beside a judged one still joins.
#
# Every other finding gates, so the body takes plain's blockers and notes. A plain blocker at the file of a lane
# blocker, within 3 lines of it, is that blocker, tagged [lane+blind], and keeps its own text under the lane finding as
# a `blind <id>: <the finding>` continuation line. One within 3 lines of a lane note is that note,
# tagged [blind: blocker] after its id (after its dimension tag in a report), and is not listed again; its text joins
# the note the same way. Past the note's four-line limit each plain blocker's lines join into one, `; ` between them,
# and one that still does not fit is appended to the fourth line, in parentheses when that line is the lane's own.
# Any other is
# added after the lane's blockers as [blind], numbered after the lane's highest B id. A plain note within 3 lines of
# any lane finding but a dismissal is that finding and is not listed again. Any other plain note is added after the lane's notes as
# [blind], numbered after the lane's highest N id. No session edits a [blind] note, so the join keeps it within
# verdict-check.sh's four-line note limit: a continuation line after the third is appended to the third. An added
# finding, or a plain blocker merged into a lane finding, turns an approve into a needs-work: line 1 becomes `verdict:
# needs-work`, the Summary's first line `Not mergeable yet.`, and a `Nothing to do.` line names the [blind] findings
# (`Fix the findings in Findings.` when the join added none). An added finding also drops the lane's
# `None.` or `None open. <n> resolved, listed in ## Notes.` line; the resolved fold in `## Notes` stays. With no plain draft, `## Notes` says why
# and the lane's verdict stands as written.
#
# --changed names the changed-line set of a later review (tools/changed-lines.sh): one `<path>:<first>-<last>` range
# per line. With it, a plain finding the join would add is left out when its site is on no changed line. A site
# matches a range when one path equals the other or ends the other after a `/`. A plain finding with no site is still
# added: the join cannot place it. Without --changed, every such finding is added, as in a first review.
#
# --demoted says that the lane session could demote a finding to a `- later-round note: <site> blind <id> — <the
# finding>` line. With it, each `blind <id>` before such a line's first ` — `, one or several, takes out that plain
# finding, its fate demoted, when the finding's first path:line is in a .md file. Any other named finding joins as if
# no line named it, so a note cannot hide a defect in code. The join removes each `blind <id>` there from the note it
# prints: a later verdict carries the note on, and by then the id is another finding's. Without --demoted, a later-round
# note takes out nothing and is printed as written.
#
# The body ends under `## Notes` with one visible line, `lane vs blind: <a> agreed, <d> rated differently, <l> lane
# alone, <p> blind alone` (plus `; blind flipped the verdict`), or `lane vs blind: the blind review did not return`,
# then one hidden `<!-- plain-vs-lane: {json} -->` line (v 6) for scripts that aggregate across PRs. The counts pair
# every finding of both reviews, notes, dismissals and judged-out findings included, one to one, by the same site rule
# (nearest first, then the same severity); a lane note a plain blocker tagged is that blocker's pair, rated
# differently. The comment names the plain review "blind". A plain `ticket-unavailable` note, with or without a
# site before it, means plain read no ticket, or not all its comments; it is in no count and no row. Sites are a proxy: two findings
# at one site are paired whatever they say.
#
# --telemetry is one JSON object of the caller's facts: head, base, worktree, t0, tr, mode, lead_model, ticket_source,
# record, blind_envelope and lead_envelope (the paths of the `claude -p` JSON results), rel_review_toolkit, prompts
# (the caller's prompt files), blind_status and self (the keys the session reports itself). A key it lacks is null.
# The line holds no text: a value that is not the enum, number, sha or release its key takes is null. Its keys:
#   v 6 · tool (--format) · rel (this plugin's plugin.json version, and rel_review_toolkit) · h (sha256 over the prompt files)
#   · head, base, t0, tr · tj (the join's epoch) · mode · ctx (ticket_source, record, and files, added, deleted from
#   `git diff --numstat base...head` in the worktree) · m (the lead and blind model ids) · vd (both sessions' own
#   verdicts, before the join adds anything) · lead and blind usage: usd, in, out, cr, cw and turns from the envelope, or usd from --*-cost when no
#   envelope file exists, and s from --*-wall; null when nothing about the session was measured · blind_status · f · cut
#   · self.
# `f` holds one row per finding of each review, disagreements first, at most 150, with `cut` counting the rest: src
# (lead or blind), id, class (b, n or d), category (a report's dimension tag, lowercase with hyphens, `other` for a
# repo's own tag), path, line, pair (findings the join matched share it), distance (the lines between the pair) and
# a blind row's fate: its posted id, else judged-out, decided or demoted (the lane session's line names it), else absorbed (a
# blind blocker merged into a lane finding another already matched), else paired, else dropped-unchanged.
#
# Exit: 0 the joined verdict on stdout · 2 usage, or the lane draft, the --pass1 draft, the --changed set or the
# --telemetry file cannot be read, --format verdict has no --pass1, or the --pass1 draft has no `## Findings` line. The
# same for the --outsider draft, a record or a ticket text that cannot be read, a --withhold file that cannot be written,
# and --ticket-text with --format verdict.
set -uo pipefail
usage() { echo "usage: verdict-join.sh <lane-draft> <plain-draft or ''> [--why <text>] [--format verdict|report] [--lane-cost <usd>] [--plain-cost <usd>] [--lane-wall <s>] [--plain-wall <s>] [--ticket true|false] [--pass1 <file>, required with --format verdict] [--changed <file>] [--demoted] [--telemetry <file>] [--outsider <file>] [--record <file>] [--record-first <file>] [--withhold <file>] [--ticket-text <file>, with --format report]" >&2; exit 2; }
[ $# -ge 2 ] || usage
lane="$1" plain="$2"; shift 2
why="the blind review did not return" fmt=verdict lc="" pc="" lw="" pw="" chf="" chg=0 dem=0 tf="" tel=0 p1="" p1g=0 of="" ofg=0 rh="" rhg=0 r1="" r1g=0 wh="" whg=0 tt="" ttg=0
while [ $# -gt 0 ]; do
  case "$1" in
    --why) why="${2-}"; shift 2 ;;
    --pass1) p1="${2-}"; p1g=1; shift; [ $# -eq 0 ] || shift ;;
    --changed) chf="${2-}"; chg=1; shift 2 ;;
    --demoted) dem=1; shift ;;
    --telemetry) tf="${2-}"; tel=1; shift 2 ;;
    --outsider) of="${2-}"; ofg=1; shift; [ $# -eq 0 ] || shift ;;
    --record) rh="${2-}"; rhg=1; shift; [ $# -eq 0 ] || shift ;;
    --record-first) r1="${2-}"; r1g=1; shift; [ $# -eq 0 ] || shift ;;
    --withhold) wh="${2-}"; whg=1; shift; [ $# -eq 0 ] || shift ;;
    --ticket-text) tt="${2-}"; ttg=1; shift; [ $# -eq 0 ] || shift ;;
    --ticket) case "${2-}" in true|false) : ;; *) usage ;; esac; shift 2 ;;
    --format) fmt="${2-}"; case "$fmt" in verdict|report) : ;; *) usage ;; esac; shift 2 ;;
    --lane-cost) lc="${2-}"; shift 2 ;;
    --plain-cost) pc="${2-}"; shift 2 ;;
    --lane-wall) lw="${2-}"; shift 2 ;;
    --plain-wall) pw="${2-}"; shift 2 ;;
    *) usage ;;
  esac
done
[ -f "$lane" ] && [ -r "$lane" ] || { echo "verdict-join: cannot read the lane draft $lane" >&2; exit 2; }
[ "$chg" -eq 0 ] || { [ -f "$chf" ] && [ -r "$chf" ]; } || { echo "verdict-join: cannot read the changed-line set $chf" >&2; exit 2; }
[ "$fmt" = verdict ] && p1g=1
[ "$p1g" -eq 0 ] || { [ -f "$p1" ] && [ -r "$p1" ]; } || { echo "verdict-join: cannot read the pass-1 draft ${p1:-(no --pass1 given)}" >&2; exit 2; }
[ "$p1g" -eq 0 ] || grep -qE '^## Findings[[:space:]]*$' "$p1" || { echo "verdict-join: the pass-1 draft $p1 has no ## Findings line, so pass 1 failed" >&2; exit 2; }
[ "$fmt" = report ] || [ "$ttg" -eq 0 ] || usage
[ "$ttg" -eq 0 ] || { [ -f "$tt" ] && [ -r "$tt" ]; } || { echo "verdict-join: cannot read the ticket text ${tt:-(no name given)}" >&2; exit 2; }
[ "$ofg" -eq 0 ] || { [ -f "$of" ] && [ -r "$of" ]; } || { echo "verdict-join: cannot read the outsider draft ${of:-(no name given)}" >&2; exit 2; }
[ "$ofg" -eq 0 ] || grep -qE '^## Findings[[:space:]]*$' "$of" || { echo "verdict-join: the outsider draft $of has no ## Findings line, so its session failed" >&2; exit 2; }
[ "$rhg" -eq 0 ] || { [ -f "$rh" ] && [ -r "$rh" ]; } || { echo "verdict-join: cannot read the decision record ${rh:-(no name given)}" >&2; exit 2; }
[ "$r1g" -eq 0 ] || { [ -f "$r1" ] && [ -r "$r1" ]; } || { echo "verdict-join: cannot read the first decision record ${r1:-(no name given)}" >&2; exit 2; }
[ "$whg" -eq 0 ] || { [ -n "$wh" ] && : > "$wh"; } 2>/dev/null || { echo "verdict-join: cannot write the withheld lines to ${wh:-(no name given)}" >&2; exit 2; }
[ -z "$plain" ] || [ -r "$plain" ] || plain=""
num() { case "$1" in ''|*[!0-9.]*|.*) printf 'null' ;; *) printf '%s' "$1" ;; esac; }
TEL='{}'
if [ "$tel" -eq 1 ]; then
  { [ -f "$tf" ] && [ -r "$tf" ] && TEL="$(jq -sc 'if length == 1 and (.[0] | type) == "object" then .[0] else error("not one object") end' "$tf" 2>/dev/null)"; } \
    || { echo "verdict-join: cannot read the telemetry file $tf as one JSON object" >&2; exit 2; }
fi
tget() { jq -r --arg k "$1" '.[$k] | strings' <<<"$TEL"; }
# a session's model and usage from its `claude -p --output-format json` result, or null
envelope() {
  local o=""
  [ -n "$1" ] && [ -f "$1" ] && [ -r "$1" ] && o="$(jq -sc 'def n: if type == "number" then . else null end;
    if length == 1 and (.[0] | type) == "object" then .[0] | {model: ([(.modelUsage // {}) | to_entries[]] | max_by(.value.costUSD // 0) | .key?),
      usd: (.total_cost_usd | n), in: (.usage.input_tokens | n), out: (.usage.output_tokens | n),
      cr: (.usage.cache_read_input_tokens | n), cw: (.usage.cache_creation_input_tokens | n), turns: (.num_turns | n)} else null end' "$1" 2>/dev/null)"
  printf '%s' "${o:-null}"
}
hash256() { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi | cut -d' ' -f1; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
th="$(tget head)" tb="$(tget base)" tw="$(tget worktree)" be="$(tget blind_envelope)" le="$(tget lead_envelope)"
NOCTX='{"files":null,"added":null,"deleted":null}' CTX=""
if [[ "$th" =~ ^[0-9a-f]{7,40}$ && "$tb" =~ ^[0-9a-f]{7,40}$ ]] && [ -d "$tw" ]; then
  CTX="$(git -C "$tw" diff --numstat "$tb...$th" 2>/dev/null \
    | awk '{ f++; if ($1 ~ /^[0-9]+$/) a += $1; if ($2 ~ /^[0-9]+$/) d += $2 } END { printf "{\"files\":%d,\"added\":%d,\"deleted\":%d}", f, a, d }')" || CTX=""
fi
H="" prompts=() p="" all=1
while IFS= read -r p; do prompts+=("$p"); done < <(jq -r '.prompts | if type == "array" then .[] | strings else empty end' <<<"$TEL")
for p in ${prompts[@]+"${prompts[@]}"}; do [ -f "$p" ] && [ -r "$p" ] || all=0; done
[ "${#prompts[@]}" -eq 0 ] || [ "$all" -eq 0 ] || H="$(cat "${prompts[@]}" | hash256)"
[[ "$H" =~ ^[0-9a-f]{64}$ ]] || H=""
J=()
while IFS= read -r p; do J+=("$p"); done < <(jq -rcn --argjson t "$TEL" --argjson ctx "${CTX:-$NOCTX}" --argjson be "$(envelope "$be")" --argjson le "$(envelope "$le")" \
  --arg rd "$(jq -r .version "$HERE/../.claude-plugin/plugin.json" 2>/dev/null)" --arg h "$H" --argjson tj "$(date +%s)" \
  --argjson lc "$(num "$lc")" --argjson pc "$(num "$pc")" --argjson lw "$(num "$lw")" --argjson pw "$(num "$pw")" \
  --argjson ln "$([ -f "$le" ] && echo true || echo false)" --argjson bn "$([ -f "$be" ] && echo true || echo false)" '
  def sha: if type == "string" and test("^[0-9a-f]{7,40}$") then . else null end;
  def int: if type == "number" then . else null end;
  def rel: if type == "string" and test("^[0-9A-Za-z.+-]+$") then . else null end;
  def model: if type == "string" and test("^[A-Za-z0-9._:\\[\\]-]+$") then . else null end;
  def one($s): . as $v | if type == "string" and any($s[]; . == $v) then $v else null end;
  def use($e; $named; $c; $w): if ($named | not) and $c == null and $w == null then null
    else {usd: (if $named then $e.usd else $c end), in: $e.in, out: $e.out, cr: $e.cr, cw: $e.cw, turns: $e.turns, s: $w} end;
  {rel: {dev_pipeline: ($rd | rel), review_toolkit: ($t.rel_review_toolkit | rel)}, h: (if $h == "" then null else $h end),
   head: ($t.head | sha), base: ($t.base | sha), t0: ($t.t0 | int), tr: ($t.tr | int), tj: $tj, mode: ($t.mode | one(["interactive", "headless"])),
   ctx: ({ticket_source: ($t.ticket_source | one(["github", "jira", "none"])), record: ($t.record | if type == "boolean" then . else null end)} + $ctx),
   m: {lead: (($le.model // $t.lead_model) | model), blind: ($be.model | model)}},
  {lead: use($le; $ln; $lc; $lw), blind: use($be; $bn; $pc; $pw),
   blind_status: ($t.blind_status | one(["ok", "tree", "ticket", "diff", "prompt", "timeout", "no-verdict", "setup", "not-started"]))},
  {self: ($t.self | if type == "array" then [.[] | strings | select(test("^[a-z_]+$"))] else null end)}
  | tojson | .[1:-1]')
[ "${#J[@]}" -eq 3 ] || { echo "verdict-join: the telemetry could not be computed" >&2; exit 2; }
export J1="${J[0]}" J2="${J[1]}" J3="${J[2]}"

# the session's own verdict, read before the add-back can change it
case "$(head -n 1 "$lane" | tr -d '\r')" in 'verdict: approve') lv=approve ;; 'verdict: needs-work') lv=needs-work ;; *) lv="" ;; esac
export NOTICKET='^- \[note\] ([BNH][0-9]+ )?([^ ]+ — )?ticket-unavailable([^A-Za-z0-9_-]|$)'
if [ -z "$p1" ]; then DRAFT="$(cat "$lane")"; else
  # shellcheck disable=SC2016  # an awk program, not shell
  DRAFT="$(awk -v pf="$p1" '
    function add(c,   k, any) {
      for (k = 1; k <= np; k++) if (cls[k] == c && newid[k] != "") {
        s = "- [" (c == "B" ? "blocker" : "note") "] " newid[k] " [pass-1] " text[k] "\n" cont[k]
        gsub(/Ready to merge\?/, "Ready to merge", s); printf "%s", s; newid[k] = ""; any = 1
      }
      return any
    }
    BEGIN {
      DASH = " — "
      while ((getline l < pf) > 0) {
        sub(/\r$/, "", l)
        if (l ~ /^## /) { inf = l ~ /^## Findings[ \t]*$/; open = 0; continue }
        if (!inf) continue
        if (l ~ ENVIRON["NOTICKET"]) { open = 0; continue }
        if (match(l, /^- \[(blocker|note)\] /)) {
          cls[++np] = l ~ /^- \[blocker/ ? "B" : "N"; t = substr(l, RLENGTH + 1)
          if (match(t, /^[BNH][0-9]+ /)) { id[np] = substr(t, 1, RLENGTH - 1); t = substr(t, RLENGTH + 1) }
          text[np] = t; open = 1; continue
        }
        if (!open || l !~ /^[ \t]+[^ \t]/) { open = 0; continue }
        sub(/^[ \t]+/, "", l)
        if (++nc[np] <= 3 || cls[np] == "B") cont[np] = cont[np] "  " l "\n"
        else { sub(/\n$/, "", cont[np]); cont[np] = cont[np] " " l "\n" }
      }
    }
    { sub(/\r$/, ""); line[++n] = $0 }
    /^## / { sec = $0; sub(/[ \t]+$/, "", sec); next }
    sec == "## Findings" && match($0, /^- \[(blocker|note)\] [BNH][0-9]+ /) {
      t = substr($0, RLENGTH + 1); lab = substr($0, 1, RLENGTH - 1); sub(/^.* /, "", lab)
      c = substr(lab, 1, 1); if (substr(lab, 2) + 0 > top[c]) top[c] = substr(lab, 2) + 0
      while (match(t, /^\[(pass-1|outsider) [BNH][0-9]+\] /) || match(t, /^\[outsider\] /)) {
        if (t ~ /^\[pass-1/) held[substr(t, 9, RLENGTH - 10)] = 1
        t = substr(t, RLENGTH + 1)
      }
    }
    sec == "## Notes" && match($0, /^- (dropped|decided|later-round note): /) {
      t = substr($0, RLENGTH + 1); p = index(t, DASH); if (p) t = substr(t, 1, p - 1)
      t = " " t " "
      while (match(t, /[ (`[]pass-1 [BNH][0-9]+[] )`,;.]/)) { held[substr(t, RSTART + 8, RLENGTH - 9)] = 1; t = substr(t, RSTART + RLENGTH - 1) }
    }
    END {
      for (k = 1; k <= np; k++) if (!(id[k] in held)) { nadd++; newid[k] = cls[k] (++top[cls[k]]) }
      flip = nadd && line[1] == "verdict: approve"; sec = ""
      for (i = 1; i <= n; i++) {
        l = line[i]
        if (i == 1 && flip) l = "verdict: needs-work"
        if (l ~ /^## /) {
          if (sec == "## Findings") { any = add("B"); any = add("N") || any; if (any) print "" }
          sec = l; sub(/[ \t]+$/, "", sec)
        }
        else if (sec == "## Summary" && flip) {
          if (!first && l ~ /[^ \t]/) { first = 1; l = "Not mergeable yet." }
          if (l == "Nothing to do.") l = "Fix the findings in Findings."
        }
        else if (sec == "## Findings") {
          if (nadd && (l == "None." || l ~ /^None open\. [0-9]+ resolved, listed in ## Notes\.$/)) continue
          if (l ~ /^- \[note\] /) add("B")
        }
        print l
      }
      if (sec == "## Findings") { add("B"); add("N") }
    }' "$lane")" || { echo "verdict-join: the pass-1 draft $p1 could not be joined" >&2; exit 2; }
fi

# It works on bytes, and a draft with no outsider blocker and nothing to withhold leaves it as it came in. A withheld
# line that can judge a blind finding goes on to the blind join behind a \002, which reads it and never prints it.
# shellcheck disable=SC2016  # a perl program, not shell
OUTSIDER_PROG='
  use strict; use warnings;
  my ($draft, $operator_rows, $withhold, $format, $ticket_file) = @ARGV;
  my $report = $format eq "report";
  my $D = " — "; my $ID = qr/[BNH][0-9]+/;
  my $LOC = qr{(?=[^\s:]*[A-Za-z])[\w\@./()\[\]-]+:[0-9]+(?:-[0-9]+)?};
  my %own = map { $_ => 1 } split " ", $operator_rows;
  sub cut { my $p = index($_[0], $D); return $p < 0 ? ($_[0], "") : (substr($_[0], 0, $p), substr($_[0], $p + length $D)) }
  sub ids { my ($kind, $s) = @_; my @f; $s = " $s "; push @f, $1 while $s =~ /[ (`\[]\Q$kind\E ($ID)(?=[\] )`,;.])/g; return @f }
  sub useless { return $_[0] =~ /(?:^|$D)[\s*_"`]*useless protection:/i }
  sub defect {
    my ($t) = @_; my ($site, $d) = cut($t);
    # a finding of a report can have no site, and then its text starts with the dimension
    if ($d !~ /\S/ || ($report && $site !~ $LOC)) { $d = $t; $d =~ s/^\[[A-Za-z0-9 _.\/-]+\] // if $report }
    $d =~ s/^\s+|\s+$//g; return $d;
  }
  sub plain { my ($s) = @_; $s =~ s/\s+/ /g; $s =~ s/^ | $//g; return $s }
  my $ticket = "";
  if ($ticket_file ne "") {
    open(my $fh, "<", $ticket_file) or die "cannot read $ticket_file: $!\n";
    $ticket = plain(do { local $/; my $in = <$fh>; defined $in ? $in : "" });
  }
  # the sentence and the finding can both hold a dash, so each place where the quote can start is tried
  sub in_ticket {
    my ($s) = @_;
    return 0 if $ticket eq "" || $s !~ s/"\s*$//;
    while ($s =~ /$D"/g) { my $q = plain(substr($s, pos $s)); return 1 if $q =~ /[A-Za-z0-9]/ && index($ticket, $q) >= 0 }
    return 0;
  }
  sub proved {
    my ($s) = @_; my @code;
    $s =~ s/(`+)(.+?)\1/push @code, $2; "\001$#code\001"/ge;
    return 0 if $s =~ /\btoo small\s*:/i || $s =~ /$D\s*too small\b/i;
    my @part = split /\Q$D\E/, $s;
    return 0 if @part < 2;
    my $quote = $part[-1];
    $quote =~ s/\001([0-9]+)\001/my $n = $1; $code[$n] =~ m{^\s*$LOC\s*$} ? $code[$n] : "\001$n\001"/ge;
    return $quote =~ /$LOC[^\001]*\001([0-9]+)\001(?!\s*(?:→|->))/ && $code[$1] =~ /\S/;
  }

  my @l = split /\n/, do { local $/; my $in = <STDIN>; defined $in ? $in : "" }, -1;
  pop @l if @l && $l[-1] eq "";
  my ($sec, $max, $risk_at, @open, %entry, %held) = ("", 0);
  for my $i (0 .. $#l) {
    if ($l[$i] =~ /^## /) { ($sec = $l[$i]) =~ s/[ \t]+$//; next }
    if ($sec eq "## Findings" && $l[$i] =~ /^(- \[blocker\] B([0-9]+) )(.*)$/) {
      my ($start, $n, $t) = ($1, $2, $3); my (@id, $marks, $other); $marks = 0; $other = "";
      $max = $n if $n > $max;
      while ($t =~ s/^(\[(?:pass-1(?: $ID)?|outsider(?: ($ID))?)\] )//) {
        my ($m, $id) = ($1, $2);
        if ($m =~ /^\[outsider/) { $marks++; push @id, $id if defined $id } else { $other .= $m }
      }
      next if !$marks;
      $held{$id[0]} = 1 if @id;
      $l[$i] = $start . "[outsider" . (@id ? " $id[0]" : "") . "] $other$t" if $marks > 1;
      $entry{$i} = 1; push @open, $t;
    }
    elsif ($sec eq "## Notes" && $l[$i] =~ /^- (dropped|decided): (.*)$/) {
      my $kind = $1; my ($named, $rest) = cut($2);
      my $ends = $kind eq "dropped" ? proved($rest)
        : !useless($rest) && (($rest =~ /\b(D-[0-9]+)[^A-Za-z0-9]*$/ && $own{$1}) || in_ticket($rest));
      next if !$ends;
      for (ids("outsider", $named)) { $held{$_} = 1 if $kind eq "dropped"; $held{"row $_"} = 1 if $kind eq "decided" }
    }
    elsif ($sec eq "## Notes" && $l[$i] =~ /^- risk:/) { $risk_at = $i if !defined $risk_at }
  }

  my (@add, %seen, $in, $cur);
  if ($draft ne "") {
    open(my $fh, "<", $draft) or die "cannot read $draft: $!\n";
    while (my $s = <$fh>) {
      $s =~ s/\r?\n?$//; $s =~ s/Ready to merge\?/Ready to merge/g;
      if ($s =~ /^## /) { $in = $s =~ /^## Findings\s*$/; $cur = undef; next }
      next if !$in;
      if ($s =~ /^- \[blocker\] (.*)$/) {
        my $t = $1; my $id = $t =~ s/^($ID) // ? $1 : "";
        $t =~ s/^(?:\[outsider[^\]]*\] )+//;
        $id = "" if $id ne "" && $seen{$id}++;
        $cur = undef;
        next if $id ne "" && ($held{$id} || ($held{"row $id"} && !useless($t)));
        $cur = { id => $id, text => $t, more => [] }; push @add, $cur;
      }
      elsif ($s =~ /^[ \t]+(\S.*)$/) { push @{ $cur->{more} }, "  $1" if $cur }
      else { $cur = undef }
    }
    close $fh;
  }

  my @o = @l;
  if (@open || @add) {
    my $gain = defect(@open ? $open[0] : $add[0]{text});
    my $risk = "- risk: critical$D$gain";
    my $flip = @add && $l[0] eq "verdict: approve";
    my ($found, $noted, $first); @o = (); $sec = "";
    for (my $i = 0; $i < @l; $i++) {
      my $s = $l[$i];
      if ($s =~ /^## /) {
        ($sec = $s) =~ s/[ \t]+$//; push @o, $s;
        if (!$report && $sec eq "## Notes" && !$noted++ && !defined $risk_at) { push @o, "", $risk }
        next if $sec ne "## Findings" || $found++;
        my (@top, @rest); my $to = \@rest;
        while ($i < $#l && $l[$i + 1] !~ /^## /) {
          my $y = $l[++$i];
          if ($y =~ /^- \[/) { $to = $entry{$i} ? \@top : \@rest }
          elsif ($y !~ /^[ \t]+\S/) { $to = \@rest; next if @add && $y =~ /^None(?:\.| open\. [0-9]+ resolved, listed in ## Notes\.)$/ }
          push @$to, $y;
        }
        for my $f (@add) { $max++; push @top, "- [blocker] B$max [outsider" . ($f->{id} ne "" ? " $f->{id}" : "") . "] $f->{text}", @{ $f->{more} } }
        shift @rest while @rest && $rest[0] !~ /\S/;
        pop @rest while @rest && $rest[-1] !~ /\S/;
        push @o, "", @top, @rest, $i < $#l ? "" : ();
        next;
      }
      if ($i == 0 && $flip) { $s = "verdict: needs-work" }
      elsif ($sec eq "## Summary") {
        next if $report && $s =~ /^Critical change:/;
        my $head = $s =~ /\S/ && !$first++;
        if ($flip) { $s = $head ? "Not mergeable yet." : $s eq "Nothing to do." ? "Fix the findings in Findings." : $s }
        if ($report && $head) { push @o, $s, "Critical change: $gain"; next }
      }
      elsif (!$report && $sec eq "## Notes" && $s =~ /^- risk:/) { next if $i != $risk_at; $s = $risk }
      push @o, $s;
    }
    push @o, "", "## Notes", "", $risk if !$report && !$noted;
  }

  if ($withhold ne "") {
    my (%leak, @kept, @out, $hidden); $sec = "";
    for (@o) {
      next if !/^\s*- old leak:(.*)$/;
      my ($named) = cut($1);
      for my $kind ("outsider", "pass-1", "blind") { $leak{"$kind $_"} = 1 for ids($kind, $named) }
    }
    for my $s (@o) {
      if ($hidden && $s =~ /^[ \t]+\S/ && $s !~ /^\s*- old leak:/) { push @out, $s; next }
      $hidden = 0;
      if ($s =~ /^## /) { ($sec = $s) =~ s/[ \t]+$// }
      my $names = 0;
      if ($sec eq "## Notes" && $s =~ /^- (?!resolved:|risk:)/) {
        for my $kind ("outsider", "pass-1", "blind") { $names ||= $leak{"$kind $_"} for ids($kind, $s) }
      }
      if ($s =~ /^\s*- old leak:/) { $hidden = 1 }
      elsif ($names) { $hidden = 1; push @kept, "\002$s" if $s =~ /^- (?:dropped|decided|later-round note):/ }
      if ($hidden) { push @out, $s } else { push @kept, $s }
    }
    @o = @kept;
    open(my $fh, ">", $withhold) or die "cannot write $withhold: $!\n";
    print $fh map { "$_\n" } @out;
    close($fh) or die "cannot write $withhold: $!\n";
  }
  print map { "$_\n" } @o;'
rows=""
if [ "$rhg" -eq 1 ] && [ "$r1g" -eq 1 ]; then
  rows="$(bash "$HERE/record-changes.sh" --operator-rows "$r1" "$rh")" || { echo "verdict-join: the operator's rows of $rh could not be read" >&2; exit 2; }
fi
[ $((rhg + r1g)) -eq 0 ] || tt=""
DRAFT="$(perl -C0 -e "$OUTSIDER_PROG" "$of" "$rows" "$wh" "$fmt" "$tt" <<<"$DRAFT")" || { echo "verdict-join: the outsider findings could not be joined" >&2; exit 2; }

# shellcheck disable=SC2016  # an awk program, not shell
awk -v pf="$plain" -v lv="$lv" -v cf="$chf" -v chg="$chg" -v dem="$dem" -v why="$why" -v fmt="$fmt" '
  # LOCKSTEP-BEGIN verdict-join-loc
  # the first path:line in s: an extensionless path (Makefile:12) counts; a URL host:port, a bare id (B1:2) or a time does not.
  # A segment may hold a balanced [..], [[..]] or (..) group without a slash (app/[id]/page.tsx), so [x](a.ts:1) yields a.ts:1
  function loc(s,   m, p, pre) {
    while (match(s, /([A-Za-z0-9_@.\/-]|\[\[[A-Za-z0-9_@.-]+\]\]|\[[A-Za-z0-9_@.-]+\]|\([A-Za-z0-9_@.-]+\))+:[0-9]+/)) {
      m = substr(s, RSTART, RLENGTH); pre = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""; s = substr(s, RSTART + RLENGTH)
      p = m; sub(/:[0-9]+$/, "", p)
      if (pre == ":" || index(m, "//") || p ~ /^[BNH][0-9]+$/ || p ~ /^[0-9.]+$/) continue
      sub(/^\.\//, "", m); return m
    }
    return ""
  }
  # LOCKSTEP-END verdict-join-loc
  function near(a, b,   pa, pb, d) {
    if (a == "" || b == "") return 0
    pa = a; sub(/:[0-9]+$/, "", pa); pb = b; sub(/:[0-9]+$/, "", pb); if (pa != pb) return 0
    d = substr(a, length(pa) + 2) - substr(b, length(pb) + 2); return d <= 3 && d >= -3
  }
  function lineof(a) { sub(/^.*:/, "", a); return a + 0 }
  function onchanged(s,   p, n, k, c) {
    if (!chg || s == "") return 1
    p = s; sub(/:[0-9]+$/, "", p); n = lineof(s)
    for (k = 1; k <= nc; k++) {
      c = cpath[k]
      if (c != p && substr(c, length(c) - length(p)) != "/" p && substr(p, length(p) - length(c)) != "/" c) continue
      if (n >= clo[k] && n <= chi[k]) return 1
    }
    return 0
  }
  function dist(a, b,   d) { if (!near(a, b)) return -1; d = lineof(a) - lineof(b); return d < 0 ? -d : d }
  function unready(s) { gsub(/Ready to merge\?/, "Ready to merge", s); return s }
  function added(   k, c) {
    if (done) return 0; done = 1
    for (k = 1; k <= np; k++) if (newid[k] != "") { c++; print "- [blocker] " newid[k] " [blind] " unready(ptext[k]); printf "%s", unready(pcont[k]) }
    return c
  }
  function addedn(   k, c) {
    if (ndone) return 0; ndone = 1
    for (k = 1; k <= nq; k++) if (qnewid[k] != "") { c++; print "- [note] " qnewid[k] " [blind] " unready(qtx[k]); printf "%s", unready(qcont[k]) }
    return c
  }
  function beneath(b,   k, c) {
    for (k = 1; k <= np; k++) if (pmatch[k] == b) {
      print "  blind" (pid[k] == "?" ? "" : " " pid[k]) ": " unready(ptext[k])
      c = pcont[k]; gsub(/\n  /, "\n    ", c); if (c != "") printf "  %s", unready(c)
    }
  }
  function folded(j,   k, c, x, t, ln, nbk, bk, o) {
    ln = nbuf
    for (k = 1; k <= np; k++) if (ptag[k] == j) {
      bk[++nbk] = "blind" (pid[k] == "?" ? "" : " " pid[k]) ": " unready(ptext[k]); buf[++nbuf] = "  " bk[nbk]
      c = split(pcont[k], x, "\n")
      for (t = 1; t < c; t++) { sub(/^[ \t]+/, "", x[t]); buf[++nbuf] = "  " unready(x[t]); bk[nbk] = bk[nbk] "; " unready(x[t]) }
    }
    if (nbuf > 4) {
      nbuf = ln; o = ln == 4
      for (k = 1; k <= nbk; k++) if (nbuf < 4) buf[++nbuf] = "  " bk[k]; else buf[4] = buf[4] (o && k == 1 ? " (" : "; ") bk[k]
      if (o) buf[4] = buf[4] ")"
    }
    for (k = 1; k <= nbuf; k++) print buf[k]
    nbuf = 0
  }
  function postedas(i) { if (i <= np) return pmatch[i] ? "" : newid[i]; return qnewid[i - np] }
  function fate(i,   p) {
    p = postedas(i); if (p != "") return p
    if (i <= np) return pj[i] != "" ? pj[i] : grp(i) != "" ? (pabs[i] ? "absorbed" : "paired") : "dropped-unchanged"
    return qfate[i - np]
  }
  function grp(k) { return pmatch[k] ? "b" pmatch[k] : ptag[k] ? "n" ptag[k] : "" }
  function judged(id,   j) {
    for (j = 1; j <= nj; j++) if (jid[j] == id) return jkind[j]
    return ""
  }
  function blindid(t) { return match(t, /[ (`[]blind [BNH][0-9]+[] )`,;.]/) }
  function demotable(id,   k, c) {
    for (k = 1; k <= np; k++) if (pid[k] == id) { if (ploc[k] !~ /\.md:[0-9]+$/) return 0; c = 1 }
    for (k = 1; k <= nq; k++) if (qid[k] == id) { if (qloc[k] !~ /\.md:[0-9]+$/) return 0; c = 1 }
    return c
  }
  function later(s) { return dem && sec == "## Notes" && index(s, LRN) == 1 }
  function notehead(s,   p) { p = index(s, DASH); return " " (p ? substr(s, length(LRN) + 1, p - length(LRN) - 1) : substr(s, length(LRN) + 1)) " " }
  function unnamed(s,   p, h) {
    h = notehead(s); if (!blindid(h)) return s
    # \001 holds the place of each id, so that only the marks around an id go: a backtick both opens and closes a site
    while (blindid(h)) h = substr(h, 1, RSTART) "\001" substr(h, RSTART + RLENGTH - 1)
    do gsub(/\001([ ,;]+\001)+/, "\001", h); while (gsub(/\(\001\)|\[\001\]|`\001`/, "\001", h))
    gsub(/[,;] *\001 *[,;]/, ",", h); gsub(/ *\001/, "", h)
    gsub(/ +/, " ", h); sub(/^[ ,;]+/, "", h); sub(/[ ,;]+$/, "", h)
    p = index(s, DASH); return LRN (h == "" ? "" : " " h) (p ? substr(s, p) : "")
  }
  function dim(t,   d) {
    sub(/^\[outsider( [BNH][0-9]+)?\] /, "", t)
    if (fmt != "report" || !match(t, /^\[[A-Za-z0-9 _.\/-]+\] /)) return ""
    d = tolower(substr(t, 2, RLENGTH - 3)); gsub(/ /, "-", d)
    return index(" " DIMS " ", " " d " ") ? d : "other"
  }
  function addl(c, lab, t) { nl++; lcls[nl] = c; llab[nl] = lab; lloc[nl] = loc(t); lcat[nl] = dim(t); lline[nl] = n; return nl }
  function dismissed(t,   p) { p = index(t, DASH); return t ~ /^(Dismissed|Suppressed)\./ || (p && substr(t, p + DL) ~ /^(Dismissed|Suppressed)\./) }
  function row(j, i,   k) {
    k = (j ? lcls[j] : "0") "_" (i ? pcl[i] : "0"); m[k]++
    nr++; rj[nr] = j; ri[nr] = i; rkey[nr] = rk[k] * 1000000 + j * 1000 + i
  }
  function pair2(   b, k, j, i, bj, bi, bd, bs, d, s) {
    split("0_b n_b d_b b_0 b_n b_b n_n d_n n_0 0_n", ord, " "); for (k = 1; k <= 10; k++) rk[ord[k]] = k
    for (i = 1; i <= np; i++) { pcl[i] = "b"; plab[i] = pid[i]; plc[i] = ploc[i] }
    for (i = 1; i <= nq; i++) { pcl[np + i] = "n"; plab[np + i] = qid[i]; plc[np + i] = qloc[i] }
    pt = np + nq
    for (b = 1; b <= nb; b++) if (bagreed[b]) {
      i = 0
      for (k = 1; k <= np; k++) if (pmatch[k] == b) { puse[k] = 1; if (!i) i = k; else pabs[k] = 1 }
      luse[lj[b]] = 1; row(lj[b], i)
    }
    for (j = 1; j <= nl; j++) if (ltag[j]) {
      i = 0
      for (k = 1; k <= np; k++) if (ptag[k] == j) { puse[k] = 1; if (!i) i = k; else pabs[k] = 1 }
      luse[j] = 1; row(j, i)
    }
    for (k = 1; k <= np; k++) if (pmatch[k]) puse[k] = 1
    while (1) {
      bj = 0
      for (j = 1; j <= nl; j++) if (!luse[j]) for (i = 1; i <= pt; i++) if (!puse[i]) {
        d = dist(lloc[j], plc[i]); if (d < 0) continue
        s = lcls[j] == pcl[i] ? 0 : 1
        if (!bj || d < bd || (d == bd && s < bs)) { bj = j; bi = i; bd = d; bs = s }
      }
      if (!bj) break
      luse[bj] = 1; puse[bi] = 1; row(bj, bi)
    }
    for (j = 1; j <= nl; j++) if (!luse[j] && lcls[j] != "d") row(j, 0)
    for (i = 1; i <= pt; i++) if (!puse[i]) row(0, i)
    for (j = 1; j <= nr; j++) so[j] = j
    for (j = 2; j <= nr; j++) for (i = j; i > 1 && rkey[so[i - 1]] > rkey[so[i]]; i--) { k = so[i]; so[i] = so[i - 1]; so[i - 1] = k }
  }
  # loc() keeps only JSON-safe characters, an id is [BNH]<n>, "?" or empty, and a category or fate is a fixed word or
  # an id, so no value here needs escaping
  function q(s) { return s == "" || s == "?" ? "null" : "\"" s "\"" }
  function fent(src, id, c, l, pr, ds, cat, fa,   p) {
    p = l; sub(/:[0-9]+$/, "", p)
    nfl++; fl[nfl] = "{\"src\":\"" src "\",\"id\":" q(id) ",\"class\":\"" c "\",\"category\":" q(cat) ",\"path\":" q(p) ",\"line\":" (l == "" ? "null" : lineof(l)) \
      ",\"pair\":" (pr ? pr : "null") ",\"distance\":" (ds < 0 ? "null" : ds) ",\"fate\":" q(fa) "}"
  }
  function lent(j, pr, ds) { fent("lead", llab[j], lcls[j], lloc[j], pr, ds, lcat[j], "") }
  function bent(i, pr, ds) { fent("blind", plab[i], pcl[i], plc[i], pr, ds, "", fate(i)) }
  function flist(   r, x, j, i, k, pr, s) {
    if (pf == "") for (j = 1; j <= nl; j++) lent(j, 0, -1)
    for (r = 1; r <= nr; r++) { x = so[r]; if (rj[x] && ri[x]) { rpr[x] = ++npair; lpair[rj[x]] = npair } }
    for (r = 1; r <= nr; r++) {
      x = so[r]; j = rj[x]; i = ri[x]; pr = rpr[x] + 0
      if (j) lent(j, pr, pr ? dist(lloc[j], plc[i]) : -1)
      if (i && i <= np && grp(i) != "") { for (k = 1; k <= np; k++) if (grp(k) == grp(i)) bent(k, pr, pr ? dist(lloc[j], plc[k]) : -1) }
      # a note near a lane finding that another blind finding took still shares the pair of that lane finding
      else if (i && !pr && i > np && qlead[i - np]) { j = qlead[i - np]; bent(i, lpair[j], dist(lloc[j], plc[i])) }
      else if (i) bent(i, pr, pr ? dist(lloc[j], plc[i]) : -1)
    }
    if (pf != "") for (j = 1; j <= nl; j++) if (!luse[j] && lcls[j] == "d") lent(j, 0, -1)
    for (k = 1; k <= nfl && k <= 150; k++) s = s (k > 1 ? "," : "") fl[k]
    return s
  }
  function machine(   a, dd, la, pa, fs) {
    if (pf != "") pair2()
    fs = flist()
    a = m["b_b"] + m["n_n"]; dd = m["n_b"] + m["d_b"] + m["b_n"] + m["d_n"]; la = m["b_0"] + m["n_0"]; pa = m["0_b"] + m["0_n"]
    print ""
    if (pf == "") print "lane vs blind: the blind review did not return"
    else print "lane vs blind: " a + 0 " agreed, " dd + 0 " rated differently, " la + 0 " lane alone, " pa + 0 " blind alone" (flip ? "; blind flipped the verdict" : "")
    printf "<!-- plain-vs-lane: {\"v\":6,\"tool\":\"%s\",%s,\"vd\":{\"lead\":%s,\"blind\":%s},%s,\"f\":[%s],\"cut\":%d,%s} -->\n", fmt, ENVIRON["J1"], q(lv), q(pv), ENVIRON["J2"], fs, (nfl > 150 ? nfl - 150 : 0), ENVIRON["J3"]
  }
  function alone() { print ""; print "Joined review: " why ", so this " (fmt == "report" ? "report is review-lead alone." : "verdict is the lane review alone.") }
  BEGIN {
    DASH = " — "; DL = length(DASH); LRN = "- later-round note:"
    DIMS = "security performance maintainability complexity test-coverage database pipeline accessibility test-mutation design-fidelity completeness"
    if (chg) while ((getline l < cf) > 0) {
      sub(/\r$/, "", l)
      if (!match(l, /:[0-9]+-[0-9]+$/)) continue
      nc++; cpath[nc] = substr(l, 1, RSTART - 1); split(substr(l, RSTART + 1), rg, "-"); clo[nc] = rg[1] + 0; chi[nc] = rg[2] + 0
    }
    if (pf != "") while ((getline l < pf) > 0) {
      sub(/\r$/, "", l)
      if (pv == "" && match(l, /^verdict: (approve|needs-work)[ \t]*$/)) { pv = substr(l, 10); sub(/[ \t]+$/, "", pv) }
      if (l ~ /^## /) { psec = l; inb = 0; continue }
      if (psec !~ /^## Findings[ \t]*$/) continue
      if (l ~ ENVIRON["NOTICKET"]) { inb = 0; continue }
      if (l ~ /^- \[note\] /) {
        nq++; t = l; sub(/^- \[note\] /, "", t); qid[nq] = "?"
        if (match(t, /^[BNH][0-9]+ /)) { qid[nq] = substr(t, 1, RLENGTH - 1); t = substr(t, RLENGTH + 1) }
        qtx[nq] = t; qloc[nq] = loc(t); inb = 2; continue
      }
      if (l ~ /^- \[blocker\] /) {
        np++; t = l; sub(/^- \[blocker\] /, "", t); pid[np] = "?"
        if (match(t, /^[BNH][0-9]+ /)) { pid[np] = substr(t, 1, RLENGTH - 1); t = substr(t, RLENGTH + 1) }
        ptext[np] = t; ploc[np] = loc(t); inb = 1; continue
      }
      if (inb && l ~ /^[ \t]+[^ \t]/) {
        c = l; sub(/^[ \t]+/, "", c)
        if (inb == 1) pcont[np] = pcont[np] "  " c "\n"
        else if (++qcn[nq] <= 3) qcont[nq] = qcont[nq] "  " c "\n"
        else { sub(/\n$/, "", qcont[nq]); qcont[nq] = qcont[nq] " " c "\n" }
        continue
      }
      inb = 0
    }
  }
  { sub(/\r$/, ""); hid = sub(/^\002/, ""); if (!hid) line[++n] = $0
    if ($0 ~ /^## /) { sec = $0; sub(/[ \t]+$/, "", sec) }
    else if (sec == "## Findings" && match($0, /^- \[blocker\] B[0-9]+ /)) {
      r = RLENGTH; nb++; bline[nb] = n; bid[nb] = substr($0, 13, r - 13)
      id = substr($0, 14, r - 14) + 0; if (id > maxb) maxb = id
      bloc[nb] = loc(substr($0, r + 1)); lj[nb] = addl("b", bid[nb], substr($0, r + 1))
    }
    else if (sec == "## Findings" && $0 ~ /^- \[note\] /) {
      t = substr($0, 10); lab = "?"; if (match(t, /^[BNH][0-9]+ /)) { lab = substr(t, 1, RLENGTH - 1); t = substr(t, RLENGTH + 1) }
      if (lab ~ /^N/ && substr(lab, 2) + 0 > maxn) maxn = substr(lab, 2) + 0
      addl(dismissed(t) ? "d" : "n", lab, t)
    }
    else if (sec == "## Notes" && match($0, /^- (dropped|decided): /)) {
      jk = $0 ~ /^- dropped/ ? "judged-out" : "decided"
      t = substr($0, RLENGTH + 1); p = index(t, DASH); if (p) t = substr(t, 1, p - 1)
      t = " " t " "
      if (blindid(t)) { nj++; jkind[nj] = jk; jid[nj] = substr(t, RSTART + 7, RLENGTH - 8); if (hid) gone[jid[nj]] = 1 }
    }
    else if (later($0)) {
      t = notehead($0)
      while (blindid(t)) {
        id = substr(t, RSTART + 7, RLENGTH - 8); t = substr(t, RSTART + RLENGTH - 1)
        if (demotable(id)) { nj++; jkind[nj] = "demoted"; jid[nj] = id; if (hid) gone[id] = 1 }
      }
    }
  }
  END {
    c = np; np = 0
    for (k = 1; k <= c; k++) if (!(pid[k] in gone)) { np++; pid[np] = pid[k]; ptext[np] = ptext[k]; ploc[np] = ploc[k]; pcont[np] = pcont[k] }
    c = nq; nq = 0
    for (k = 1; k <= c; k++) if (!(qid[k] in gone)) { nq++; qid[nq] = qid[k]; qtx[nq] = qtx[k]; qloc[nq] = qloc[k]; qcont[nq] = qcont[k] }
    for (k = 1; k <= np; k++) {
      if ((pj[k] = judged(pid[k])) != "") continue
      for (b = 1; b <= nb; b++) if (near(ploc[k], bloc[b])) { pmatch[k] = b; agreed[bline[b]] = b; bagreed[b] = 1; break }
    }
    for (k = 1; k <= np; k++) if (!pmatch[k] && pj[k] == "") {
      for (j = 1; j <= nl; j++) if (lcls[j] == "n" && near(ploc[k], lloc[j])) break
      if (j <= nl) { ptag[k] = j; ltag[j] = 1; ntag[lline[j]] = j; continue }
      if (!onchanged(ploc[k])) continue; nadd++; newid[k] = "B" (maxb + nadd)
    }
    for (k = 1; k <= nq; k++) {
      if ((qfate[k] = judged(qid[k])) != "") continue
      for (j = 1; j <= nl; j++) if (lcls[j] != "d" && near(qloc[k], lloc[j])) break
      if (j <= nl) { qfate[k] = "paired"; qlead[k] = j; continue }
      if (!onchanged(qloc[k])) qfate[k] = "dropped-unchanged"
      else { naddn++; qnewid[k] = "N" (maxn + naddn) }
    }
    for (k = 1; k <= np; k++) if (pmatch[k] || ptag[k]) nmrg++
    flip = nadd + naddn + nmrg > 0 && line[1] == "verdict: approve"
    sec = ""; first = 0
    for (i = 1; i <= n; i++) {
      s = line[i]
      if (sec == "## Findings" && s ~ /^[ \t]+[^ \t]/) { if (undern) { nbuf++; buf[nbuf] = s; continue } }
      else { if (under) { beneath(under); under = 0 } if (undern) { folded(undern); undern = 0 } }
      if (i == 1 && flip) { print "verdict: needs-work"; continue }
      if (s ~ /^## /) {
        if (sec == "## Findings" && added() + addedn()) print ""
        sec = s; sub(/[ \t]+$/, "", sec); print s
        if (sec == "## Notes" && pf == "") alone()
        continue
      }
      if (sec == "## Summary" && flip) {
        if (!first && s ~ /[^ \t]/) { first = 1; print "Not mergeable yet."; continue }
        if (s == "Nothing to do.") { print (nadd + naddn ? "Fix the [blind] " (naddn ? "findings" : "blockers") " in Findings." : "Fix the findings in Findings."); continue }
      }
      if (sec == "## Findings") {
        if ((s == "None." || s ~ /^None open\. [0-9]+ resolved, listed in ## Notes\.$/) && nadd + naddn > 0) continue
        if (s ~ /^- \[note\] /) added()
        if (i in ntag) {
          match(s, /^- \[note\] ([BNH][0-9]+ )?/); h = substr(s, 1, RLENGTH); r = substr(s, RLENGTH + 1)
          if (fmt == "report" && match(r, /^\[[A-Za-z0-9 _.\/-]+\] /)) { h = h substr(r, 1, RLENGTH); r = substr(r, RLENGTH + 1) }
          nbuf = 1; buf[1] = h "[blind: blocker] " r; undern = ntag[i]; continue
        }
        if (i in agreed) { match(s, /^- \[blocker\] B[0-9]+ /); print substr(s, 1, RLENGTH) "[lane+blind] " substr(s, RLENGTH + 1); under = agreed[i]; continue }
      }
      print later(s) ? unnamed(s) : s
    }
    if (under) beneath(under)
    if (undern) folded(undern)
    if (sec == "## Findings") { added(); addedn() }
    if (sec != "## Notes") { print ""; print "## Notes"; if (pf == "") alone() }
    machine()
  }' <<<"$DRAFT"
