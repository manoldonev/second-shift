#!/usr/bin/env bash
# post-pending-review.sh — posts a review's report on its PR as a pending review, under the caller's own gh login.
#
# Usage: post-pending-review.sh [--check] [--crops <dir>] [--skip <ids>] [--repo <owner/name>] [--worktree <dir>] <pr> <report>
#
# The report is in the lane verdict grammar: line 1 `verdict: approve|needs-work`, line 2 `reviewed: <full sha>`, and
# `reviewed-by: second-shift review-lead`, the manual review's `reviewed-by: second-shift review` or frame-compare's
# `reviewed-by: second-shift frame-compare` on line 3, or on line 4 after a `reason:` line. Before any gh call the report
# must pass dev-pipeline's verdict-check.sh in its no-record mode, found through plain-review-tools.sh; a report that
# fails it, or a checker that cannot run, is refused and nothing is posted. The sha is the review's commit_id. It must
# be the PR's head or one of its commits; when it is not the head, the review is still posted and the output says the
# PR has moved on.
# --check runs only these checks, before the offer, and posts nothing. With a pending review of the caller's on the
# PR it also prints one line for each comment of that review: its path, its line and its text. For a manual review's
# report and a frame-compare report it names the findings that would get no comment, and says when a post adds nothing.
#
# A pending review of the caller's already on the PR is added to, never submitted or deleted. Each inline finding
# becomes a new comment of it. Then a review-lead report's body goes below the review's own text, after a `---` line. A
# manual review's report leaves that text alone, because its verdict is on the PR, and each finding that got no
# comment is printed instead; when none got one, the output says that nothing was added. A new comment has no commit field and lands on the PR's current diff, so when the PR has
# moved on no comment is added. A finding whose comment GitHub refuses counts as not inline.
#
# A frame-compare report posts inline comments only, to a new or an existing pending review. The body of a new one is the
# attribution line alone. Each finding that got no comment is printed, and its pictures are not uploaded; when none gets
# one, no review is created. The comments, and a new review's commit_id, are on the PR's head. When the PR has moved on, a
# finding's line is followed to its number on that head, and a line that a later commit changed, or whose file was
# renamed, gets no comment.
# --skip names, by id and separated by commas, the findings that the pending review already states: no comment, no
# picture, and only the pointer line of a blocker in the text.
#
# A finding names a picture on a continuation line as `![<alt>](./<file name>)`, outside code. With --crops, each .png
# file of <dir> that a posted finding names is uploaded once, after every check passed, and its link replaces the file
# name. A picture that has no upload leaves `(<alt>: picture not uploaded, <reason>)` in its place and never stops the
# post. Without --crops nothing is uploaded. GitHub does not document the upload address: it is the one that
# `gh pr comment --attach` calls.
#
# Each `## Findings` entry whose first path:line is inside a hunk of `<PR base>...<sha>`, diffed in --worktree, is one
# inline comment on the right side: the defect and its continuation lines, without the id, the site and the
# [blocker]/[note] tag, with its pillar tag. The body is the report without the inline findings and without its run
# metadata: one `Reviewed by <the reviewed-by line's tool and release>.` line replaces the head lines, and the
# `lane vs blind:` and `Joined review:` lines, each `- dropped:` line of `## Notes` with the indented lines that continue
# it, and a `## Notes` heading that these lines alone filled are left out. The
# hidden `<!-- plain-vs-lane: ` line is kept as the body's last line, after one blank line, with no path and no line
# in its `f` rows, every other byte as the report has it, and without @-mention backticks. It is left out, and the output says
# so, when the body with it would pass 60,000 bytes or when the body ends inside an open code fence. In
# the body and inline, [blind], [lane+blind], [blind: blocker] and [outsider <id>] are dropped and [Scope completeness] reads [Completeness]; a repo's own
# tag is posted as written. The report file is not changed. An inline [blocker] keeps one line
# `- [blocker] B<n> path:line — <first sentence>`, and when a note went inline `## Findings` ends with
# `<k> notes are inline comments.` A finding not posted inline stays in full. When the base commit cannot be fetched,
# the review has no inline comments, the body is the whole report less its run metadata, and the output says why. An
# @-mention outside code is wrapped in backticks, so no one is notified.
#
# Writes, through plain gh: the uploads, then the one review creation, or the new comments and the new text of the
# pending review. A failed write is reported and never retried.
# Exit: 0 posted, or --check found it postable · 1 refused or failed, the reason on stderr; when only the text could not
# be added to a pending review, the reason names the comments that were · 2 usage, a --crops value that is not a
# readable directory, a --skip id that the report lacks, or the report lacks its head lines.
set -uo pipefail
usage() { echo "usage: post-pending-review.sh [--check] [--crops <dir>] [--skip <ids>] [--repo <owner/name>] [--worktree <dir>] <pr> <report>" >&2; exit 2; }
REPO="" WT="." CHECK=0 CROPS="" SKIP=","
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1; shift ;;
    --crops) [ $# -ge 2 ] || usage; CROPS="$2"; shift 2
      [ -d "$CROPS" ] && [ -r "$CROPS" ] && [ -x "$CROPS" ] || { echo "post-pending-review: --crops $CROPS is not a readable directory" >&2; exit 2; } ;;
    --skip) [ $# -ge 2 ] || usage; SKIP=",${2// /},"; shift 2 ;;
    --repo) REPO="${2-}"; shift 2 ;;
    --worktree) WT="${2-}"; shift 2 ;;
    --*) usage ;;
    *) break ;;
  esac
done
[ $# -eq 2 ] || usage
PR="$1" REPORT="$2"
case "$PR" in ''|*[!0-9]*) usage ;; esac
[ -r "$REPORT" ] || { echo "post-pending-review: cannot read the report $REPORT" >&2; exit 2; }
l1="$(sed -n '1{s/\r$//;p;}' "$REPORT")"; l2="$(sed -n '2{s/\r$//;p;}' "$REPORT")"
l3="$(sed -n '3{s/\r$//;p;}' "$REPORT")"; l4="$(sed -n '4{s/\r$//;p;}' "$REPORT")"
case "$l1" in "verdict: approve"|"verdict: needs-work") : ;; *) echo "post-pending-review: line 1 of $REPORT is not its verdict line" >&2; exit 2 ;; esac
SHA="${l2#reviewed: }"
[ "$l2" != "$SHA" ] && [[ "$SHA" =~ ^[0-9a-f]{40}$ ]] || { echo "post-pending-review: line 2 of $REPORT is not 'reviewed: <full sha>'" >&2; exit 2; }
case "$l3" in reason:*) by="$l4" HL=4 ;; *) by="$l3" HL=3 ;; esac
case "$by" in
  "reviewed-by: second-shift review-lead"*) KIND=lead ;;
  "reviewed-by: second-shift review"|"reviewed-by: second-shift review ("*) KIND=manual ;;
  "reviewed-by: second-shift frame-compare"|"reviewed-by: second-shift frame-compare ("*) KIND=frame ;;
  *) echo "post-pending-review: $REPORT has no 'reviewed-by: second-shift review-lead', 'reviewed-by: second-shift review' or 'reviewed-by: second-shift frame-compare' line on line 3, or on line 4 after a reason line" >&2; exit 2 ;;
esac
while IFS= read -r i; do
  [ -z "$i" ] || awk -v i="$i" '/^## / { on = /^## Findings/ } on && (index($0, "- [blocker] " i " ") == 1 || index($0, "- [note] " i " ") == 1) { f = 1 } END { exit !f }' "$REPORT" \
    || { echo "post-pending-review: --skip $i is not a finding of $REPORT" >&2; exit 2; }
done < <(tr ',' '\n' <<<"$SKIP")
die() { echo "post-pending-review: $*" >&2; exit 1; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PT="$(bash "$HERE/plain-review-tools.sh" 2>&1)" || die "the report's format could not be checked: $PT; nothing posted"
[ -f "$PT/verdict-check.sh" ] || die "the report's format could not be checked: $PT has no verdict-check.sh; nothing posted"
vc="$(bash "$PT/verdict-check.sh" "$REPORT" 2>&1)"; vrc=$?
case "$vrc" in
  0) : ;;
  1) die "the report fails verdict-check.sh, so nothing is posted: $(tr '\n' ';' <<<"$vc" | sed 's/;$//; s/;/; /g')" ;;
  *) die "the report's format could not be checked (verdict-check.sh exit $vrc: $(tr '\n' ' ' <<<"$vc" | sed 's/ *$//')); nothing posted" ;;
esac

T="$(mktemp -d "${TMPDIR:-/tmp}/post-pending-review.XXXXXX")" || die "no temp dir"
trap 'rm -rf "$T"' EXIT

if [ -z "$REPO" ]; then
  REPO="$(gh repo view --json nameWithOwner 2>/dev/null | jq -r '.nameWithOwner // empty' 2>/dev/null)"
  [ -n "$REPO" ] || die "the repo slug could not be read; pass --repo"
fi
me="$(gh api user 2>/dev/null | jq -r '.login // empty' 2>/dev/null)"
[ -n "$me" ] || die "your gh login could not be read"
refs="$(gh pr view "$PR" --repo "$REPO" --json headRefOid,baseRefOid 2>/dev/null | jq -r '"\(.headRefOid // "") \(.baseRefOid // "")"' 2>/dev/null)"
read -r HEAD BASE <<<"$refs"
[ -n "${HEAD:-}" ] && [ -n "${BASE:-}" ] || die "PR #$PR could not be read"
# The commit list stops at 250, so the head is accepted without it.
if [ "$SHA" != "$HEAD" ]; then
  commits="$(gh api "repos/$REPO/pulls/$PR/commits" --paginate 2>/dev/null | jq -r '.[].sha' 2>/dev/null)" \
    || die "the commits of PR #$PR could not be read"
  grep -qx "$SHA" <<<"$commits" \
    || die "the reviewed commit $SHA is not one of PR #$PR's commits (its head is $HEAD); nothing posted"
fi
# the caller's pending review as one JSON object, or nothing
mypending() {
  gh api "repos/$REPO/pulls/$PR/reviews" --paginate 2>/dev/null \
    | jq -c --arg me "$me" '.[] | select(.state == "PENDING" and (.user.login // "") == $me) | {id, node: (.node_id // ""), url: (.html_url // ""), body: (.body // "")}' 2>/dev/null
}
pending="$(mypending)" || die "the reviews of PR #$PR could not be read"
pending="$(head -1 <<<"$pending")"
PID="" PNODE="" PNAME=""
if [ -n "$pending" ]; then
  PID="$(jq -r .id <<<"$pending")"; PNODE="$(jq -r .node <<<"$pending")"; PNAME="$(jq -r '"\(.id) \(.url)"' <<<"$pending")"
elif [ -n "${SKIP//,/}" ]; then die "--skip names findings that your pending review states, and you have no pending review on PR #$PR; nothing posted"
fi

inline=1 why="" off="not on a changed line"
AT="$SHA"; [ "$KIND" != frame ] || AT="$HEAD" # the commit that the comments sit on
: > "$T/hunks"; : > "$T/since"
for c in "$BASE" "$AT"; do
  [ "$c" != "$SHA" ] || continue
  git -C "$WT" cat-file -e "$c^{commit}" 2>/dev/null \
    || GIT_TERMINAL_PROMPT=0 git -C "$WT" fetch --quiet --no-tags origin "$c" >/dev/null 2>&1
done
if [ "$KIND" != frame ] && [ -n "$PID" ] && [ "$SHA" != "$HEAD" ]; then inline=0 why="the PR has moved on, and a comment added to a pending review lands on the PR's current diff"
elif ! git -C "$WT" cat-file -e "$BASE^{commit}" 2>/dev/null; then inline=0 why="the PR's base commit $BASE could not be fetched"
elif ! git -C "$WT" cat-file -e "$SHA^{commit}" 2>/dev/null; then inline=0 why="the reviewed commit $SHA is not in $WT"
elif ! git -C "$WT" cat-file -e "$AT^{commit}" 2>/dev/null; then inline=0 why="the PR's head $AT could not be fetched"
elif ! git -C "$WT" -c core.quotePath=false -c diff.interHunkContext=0 diff --no-color --no-ext-diff -M -U3 --src-prefix=a/ --dst-prefix=b/ "$BASE...$AT" > "$T/diff" 2>/dev/null
then inline=0 why="git diff $BASE...$AT failed"
elif [ "$AT" != "$SHA" ]; then
  off="not on a line of the PR's current diff that reads as it did at $SHA"
  # shellcheck disable=SC2016  # an awk program, not shell
  git -C "$WT" -c core.quotePath=false -c diff.interHunkContext=0 diff --no-color --no-ext-diff --no-renames -U0 --src-prefix=a/ --dst-prefix=b/ "$SHA" "$AT" 2>/dev/null \
    | awk '/^\\/ { next } left > 0 { left--; next }
      /^--- / { p = substr($0, 5); sub(/^a\//, "", p); next }
      /^@@ / { n = split($2, o, ","); m = split($3, w, ","); oc = n > 1 ? o[2] + 0 : 1; nc = m > 1 ? w[2] + 0 : 1
        print p "\t" substr(o[1], 2) "\t" oc "\t" nc; left = oc + nc }' > "$T/since" \
    || { inline=0 why="git diff $SHA $AT failed"; }
fi
# shellcheck disable=SC2016  # an awk program, not shell
[ "$inline" = 0 ] || awk '
  /^\+\+\+ / { p = substr($0, 5); sub(/\t$/, "", p); if (p == "/dev/null") p = ""; else sub(/^b\//, "", p); next }
  /^@@ / && p != "" { if (!match($0, /\+[0-9]+(,[0-9]+)?/)) next
    r = substr($0, RSTART + 1, RLENGTH - 1); s = r + 0; c = 1; if (index(r, ",")) c = substr(r, index(r, ",") + 1) + 0
    if (c > 0) print p "\t" s "\t" s + c - 1 }' "$T/diff" > "$T/hunks"

REFUSED="," EXTRA=0 ONLYIN=0
case "$KIND" in manual) [ -z "$PID" ] || ONLYIN=1 ;; frame) ONLYIN=1 ;; esac
: > "$T/links"
# render writes the body, the inline comments and the list of pictures they name. It runs again once the uploads have
# links, and again when GitHub refused a comment.
render() {
  local counts
# shellcheck disable=SC2016  # an awk program, not shell
counts="$(awk -v dir="$T" -v inline="$inline" -v hl="$HL" -v attr="Reviewed by ${by#reviewed-by: }." -v skip="$SKIP" -v refused="$REFUSED" -v onlyin="$ONLYIN" '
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
  function closing(r, n,   off) {
    off = 0
    while (match(r, /`+/)) {
      if (RLENGTH == n) return off + RSTART + RLENGTH - 1
      off += RSTART + RLENGTH - 1; r = substr(r, RSTART + RLENGTH)
    }
    return 0
  }
  # GitHub notifies on an @ that follows no word character and starts a handle, optionally /team, outside code
  function unmention(s,   out, c, run, rest, q, prev) {
    out = ""; prev = ""
    while (s != "") {
      c = substr(s, 1, 1)
      if (c == "`") {
        match(s, /^`+/); run = substr(s, 1, RLENGTH); rest = substr(s, RLENGTH + 1); q = closing(rest, RLENGTH)
        if (q) { out = out run substr(rest, 1, q); s = substr(rest, q + 1) } else { out = out run; s = rest }
        prev = "`"; continue
      }
      if (c == "@" && prev !~ /[A-Za-z0-9_]/ && match(s, /^@[A-Za-z0-9-]+(\/[A-Za-z0-9_-]+)?/)) {
        out = out "`" substr(s, 1, RLENGTH) "`"; s = substr(s, RLENGTH + 1); prev = "`"; continue
      }
      out = out c; prev = c; s = substr(s, 2)
    }
    return out
  }
  function fence(s) { return s ~ /^ ? ? ?(```|~~~)/ }
  # each ![alt](./file) of finding k outside code becomes its link, or the reason it has none
  function pics(s, k,   o, t, q, f, a) {
    o = ""
    while (match(s, /`+|!\[[^]]*\]\(\.\/[^()\/]+\)/)) {
      o = o substr(s, 1, RSTART - 1); t = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
      if (t ~ /^`/) { q = closing(s, length(t)); o = o t substr(s, 1, q); s = substr(s, q + 1); continue }
      f = t; sub(/^!\[[^]]*\]\(\.\//, "", f); sub(/\)$/, "", f); a = substr(t, 3, length(t) - length(f) - 7)
      fp[k] = fp[k] f "\n"
      if (f in link) o = o "![" a "](" link[f] ")"
      else o = o "(" (a == "" ? "" : a ": ") "picture not uploaded" (f in nolink ? ", " nolink[f] : "") ")"
    }
    return o s
  }
  # tag(t) is the pillar tag an inline comment keeps, after retag; defect(t) is the text without the tags and the site
  function tag(t) {
    t = retag(t)
    return match(t, /^\[[A-Za-z0-9 _.\/-]+\] /) ? substr(t, 1, RLENGTH - 1) : ""
  }
  function defect(t,   l, p, d) {
    t = retag(t); sub(/^\[[A-Za-z0-9 _.\/-]+\] /, "", t)
    p = index(t, DASH)
    if (p) d = substr(t, p + DL)
    else { d = t; l = loc(d); if (l != "" && (p = index(d, l))) d = substr(d, 1, p - 1) substr(d, p + length(l)) }
    gsub(/^[ \t]+|[ \t]+$/, "", d); gsub(/[ \t][ \t]+/, " ", d)
    return d
  }
  function sentence(t,   r, p) {
    if (match(t, /\.( |$)/)) t = substr(t, 1, RSTART)
    if (length(t) > 160) { r = substr(t, 1, 160); for (p = 160; p > 0 && substr(r, p, 1) != " "; p--) ; if (p > 1) t = substr(r, 1, p - 1) "…" }
    return t
  }
  # the number that line n of p has on the commit the comments sit on, or 0 when a later commit changed it
  function now(p, n,   k, d) {
    for (k = 1; k <= ns; k++) if (sp[k] == p) {
      if (so[k] + sc[k] - (sc[k] > 0) < n) d += sn[k] - sc[k]
      else if (sc[k] > 0 && so[k] <= n) return 0
    }
    return n + d
  }
  function inhunk(p, n,   k) { for (k = 1; k <= nh; k++) if (hp[k] == p && hs[k] <= n && n <= he[k]) return 1; return 0 }
  function out(s) {
    if (fence(s)) { b[++nb] = s; infence = !infence }
    else if (infence) b[++nb] = s
    else if (s ~ /[^ \t]/ || (nb > 0 && b[nb] ~ /[^ \t]/)) b[++nb] = unmention(s)
  }
  # the join and the head lines are run metadata: the post keeps the pillar tag and drops the pass tag
  function joinline(s) { return s ~ /^(lane vs blind: |Joined review: )/ }
  # verdict-join writes the site of each row as `,"path":<null or a quote-free path>,"line":<null or digits>`
  function compact(s) { gsub(/,"path":(null|"[^"]*"),"line":(null|[0-9]+)/, "", s); return s }
  function retag(t) {
    while (sub(/^\[(blind|lane\+blind|blind: blocker|outsider( [BNH][0-9]+)?)\] /, "", t)) ;
    if (match(t, /^\[[A-Za-z0-9 _.\/-]+\] \[blind: blocker\] /)) t = substr(t, 1, RLENGTH - 17) substr(t, RLENGTH + 1)
    if (t ~ /^\[Scope completeness\] /) t = "[Completeness] " substr(t, 22)
    return t
  }
  function dropnotes(   k, j, i) {
    for (k = 1; k <= nb; k++) if (b[k] ~ /^## Notes[ \t]*$/) break
    if (k > nb) return
    for (j = k + 1; j <= nb && b[j] !~ /[^ \t]/; j++) ;
    if (j <= nb && b[j] !~ /^## /) return
    for (i = j; i <= nb; i++) b[k + i - j] = b[i]
    nb -= j - k
  }
  function countline() {
    if (!ninote) return
    while (nb > 0 && b[nb] !~ /[^ \t]/) nb--
    out(""); out(ninote == 1 ? "1 note is an inline comment." : ninote " notes are inline comments."); out("")
  }
  BEGIN {
    DASH = " — "; DL = length(DASH)
    while ((getline l < (dir "/hunks")) > 0) { split(l, h, "\t"); nh++; hp[nh] = h[1]; hs[nh] = h[2] + 0; he[nh] = h[3] + 0 }
    while ((getline l < (dir "/since")) > 0) { split(l, h, "\t"); ns++; sp[ns] = h[1]; so[ns] = h[2] + 0; sc[ns] = h[3] + 0; sn[ns] = h[4] + 0 }
    while ((getline l < (dir "/links")) > 0) { split(l, h, "\t"); if (h[1] == "ok") link[h[2]] = h[3]; else nolink[h[2]] = h[3] }
  }
  { sub(/\r$/, ""); raw[++n] = $0
    if ($0 ~ /^## /) { sec = $0; sub(/[ \t]+$/, "", sec); cur = 0; if (fstart && !fend) fend = n; if (sec == "## Findings") fstart = n; next }
    if (sec == "## Findings" && match($0, /^- \[(blocker|note)\] [BN][0-9]+ /)) {
      nf++; first[n] = nf; fb[nf] = n; fe[nf] = n; fk[nf] = substr($0, 4, 1); fpre[nf] = substr($0, 1, RLENGTH); fid[nf] = substr($0, 1, RLENGTH - 1); sub(/^.* /, "", fid[nf])
      ft[nf] = substr($0, RLENGTH + 1); fc[nf] = ""; cur = nf; cf = 0; next
    }
    if (sec == "## Findings" && cur && $0 ~ /^[ \t]+[^ \t]/) {
      c = $0; sub(/^[ \t]+/, "", c)
      if (fence(c)) cf = !cf
      else if (!cf) { raw[n] = pics(raw[n], cur); c = raw[n]; sub(/^[ \t]+/, "", c) }
      fc[cur] = fc[cur] "\n" c; fe[cur] = n; next
    }
    if ($0 ~ /[^ \t]/) cur = 0
  }
  END {
    printf "" > (dir "/index"); printf "" > (dir "/pics"); printf "" > (dir "/left")
    for (k = 1; k <= nf; k++) {
      l = loc(ft[k])
      if (index(skip, "," fid[k] ",")) { isin[k] = 1; site[k] = l; nskip++; if (fk[k] == "n") ninote++; continue }
      if (!onlyin) printf "%s", fp[k] > (dir "/pics")
      if (l == "" || !inline || index(refused, "," fid[k] ",")) continue
      p = l; sub(/:[0-9]+$/, "", p); ln = now(p, substr(l, length(p) + 2) + 0)
      if (!inhunk(p, ln)) continue
      isin[k] = 1; site[k] = l; ni++; if (fk[k] == "n") ninote++
      f = dir "/c." k; t = tag(ft[k]); d = defect(ft[k])
      m = split((t == "" ? d : t " " d) fc[k], cl, "\n")
      for (j = 1; j <= m; j++) printf "%s%s", unmention(cl[j]), (j < m ? "\n" : "") > f
      close(f); print p "\t" ln "\t" f "\t" fid[k] > (dir "/index")
      if (onlyin) printf "%s", fp[k] > (dir "/pics")
    }
    close(dir "/index"); close(dir "/pics")
    for (k = 1; k <= nf; k++) if (!isin[k]) { print fpre[k] ft[k] > (dir "/left"); for (i = fb[k] + 1; i <= fe[k]; i++) print raw[i] > (dir "/left") }
    for (i = 1; i <= n; i++) {
      if (i <= hl) { if (i == 1) out(attr); continue }
      if (raw[i] ~ /^## /) { osec = raw[i]; sub(/[ \t]+$/, "", osec) }
      if (i == fend) countline()
      if (i in first) {
        k = first[i]
        if (!isin[k]) { out(fpre[k] retag(ft[k])); continue }
        if (fk[k] == "b") out("- [blocker] " fid[k] (site[k] == "" ? "" : " " site[k]) DASH sentence(defect(ft[k])))
        i = fe[k]; continue
      }
      if (osec == "## Notes" && raw[i] ~ /^<!-- plain-vs-lane: /) { printf "%s\n", compact(raw[i]) > (dir "/machine"); continue }
      if (osec == "## Notes" && raw[i] ~ /^- dropped:/) { dropping = 1; continue }
      if (dropping && raw[i] ~ /^[ \t]+[^ \t]/) continue
      if (raw[i] ~ /[^ \t]/) dropping = 0
      if (osec == "## Notes" && joinline(raw[i])) continue
      if (osec == "## Summary" && raw[i] ~ /^Fix the \[blind\] (blockers|findings) in Findings\.$/) { s = raw[i]; sub(/\[blind\] /, "", s); out(s); continue }
      out(raw[i])
    }
    if (!fend) countline()
    dropnotes()
    while (nb > 0 && b[nb] !~ /[^ \t]/) nb--
    for (k = 1; k <= nb; k++) print b[k] > (dir "/body")
    close(dir "/body")
    print ni + 0, nf - ni - nskip, infence + 0
  }' "$REPORT")" || die "the report could not be read"
read -r NIN NBODY OPEN <<<"$counts"
left=""
if [ "$KIND" = frame ]; then echo "Reviewed by ${by#reviewed-by: }." > "$T/body"; return; fi
if [ -s "$T/machine" ]; then
  # GitHub refuses a review body over 65,536 characters; the margin covers JSON escaping and multibyte counts
  if [ "$OPEN" = 1 ]; then left="the body ends inside an open code fence"
  elif [ $(( EXTRA + $(LC_ALL=C wc -c < "$T/body") + 1 + $(LC_ALL=C wc -c < "$T/machine") )) -gt 60000 ]; then left="the body with it would pass 60,000 bytes"
  else { echo; cat "$T/machine"; } >> "$T/body"
  fi
fi
}

# upload <file name> prints the link, or prints why there is none and returns 1
upload() {
  local resp url
  case "$1" in *.png) : ;; *) echo "not a .png file"; return 1 ;; esac
  [ -f "$CROPS/$1" ] && [ -r "$CROPS/$1" ] || { echo "the file is not in the crops folder"; return 1; }
  [ -n "$RID" ] || { echo "the id of $REPO could not be read"; return 1; }
  if ! resp="$(gh api --method POST "https://uploads.github.com/user-attachments/assets?name=$(jq -rn --arg n "$1" '$n | @uri')&content_type=image%2Fpng&repository_id=$RID" \
      -H 'Content-Type: application/octet-stream' --input "$CROPS/$1" 2>"$T/err")"; then
    resp="$(head -1 "$T/err" | tr '\t' ' ')"; resp="${resp#gh: }"; echo "the upload failed${resp:+: $resp}"; return 1
  fi
  url="$(jq -r '.url // empty' <<<"$resp" 2>/dev/null)"
  [[ "$url" =~ ^https://[^[:space:]\)]+$ ]] || { echo "the upload returned no link"; return 1; }
  echo "$url"
}

[ -z "$PID" ] || EXTRA="$(jq -r .body <<<"$pending" | LC_ALL=C wc -c)"
render
if [ "$CHECK" = 1 ]; then
  if [ -n "$PID" ]; then
    # shellcheck disable=SC2016  # GraphQL variables, not shell
    stated="$(gh api graphql --paginate -f id="$PNODE" -f query='query($id: ID!, $endCursor: String) { node(id: $id) { ... on PullRequestReview { comments(first: 100, after: $endCursor) { pageInfo { hasNextPage endCursor } nodes { path line originalLine body } } } } }' 2>/dev/null \
      | jq -r '.data.node.comments.nodes[] | "pending comment: \(.path):\(.line // .originalLine // "?") — \(.body | gsub("\\s+"; " "))"' 2>/dev/null)" \
      || die "the comments of your pending review $PNAME on PR #$PR could not be read; nothing posted"
  fi
  echo "the report can be posted on PR #$PR at $AT"
  [ "$SHA" = "$HEAD" ] || echo "the PR has moved on: its head is now $HEAD, and the report reviewed $SHA"
  adds="adds to it"
  [ "$ONLYIN" = 0 ] || [ "$NIN" -gt 0 ] || adds="adds nothing to it"
  [ -z "$PID" ] || echo "you already have a pending review on PR #$PR, and a post $adds: $PNAME"
  [ "$KIND" != frame ] || [ -n "$PID" ] || [ "$NIN" -gt 0 ] || echo "a post creates no review, because no finding gets a comment"
  [ "$ONLYIN" = 0 ] || [ ! -s "$T/left" ] \
    || echo "a post adds no comment for $(awk '/^- \[(blocker|note)\] / { printf "%s%s", s, $3; s = " " }' "$T/left"): ${why:-$off}"
  [ -z "${stated:-}" ] || printf '%s\n' "$stated"
  exit 0
fi
pictures=""
if [ -n "$CROPS" ]; then
  up=0 notup=0 RID=""
  [ ! -s "$T/pics" ] || RID="$(gh api "repos/$REPO" 2>/dev/null | jq -r '.id // empty' 2>/dev/null)"
  while IFS= read -r f; do
    if r="$(upload "$f")"; then up=$((up+1)); printf 'ok\t%s\t%s\n' "$f" "$r"; else notup=$((notup+1)); printf 'no\t%s\t%s\n' "$f" "$r"; fi >> "$T/links"
  done < <(sort -u "$T/pics")
  pictures="pictures uploaded: $up; not uploaded: $notup"
  render
fi
failed() { [ -z "$pictures" ] || echo "$pictures"; die "$*"; }
notadded() { [ ! -s "$T/left" ] || { echo "the findings that were not added:"; cat "$T/left"; }; }

if [ -n "$PID" ]; then
  : > "$T/refusals"; added=""
  while IFS=$'\t' read -r p n f i; do
    [ -n "$p" ] || continue
    if jq -n --arg r "$PNODE" --arg p "$p" --argjson n "$n" --rawfile b "$f" \
        '{query: "mutation($input: AddPullRequestReviewThreadInput!) { addPullRequestReviewThread(input: $input) { thread { id } } }",
          variables: {input: {pullRequestReviewId: $r, path: $p, line: $n, side: "RIGHT", subjectType: "LINE", body: $b}}}' > "$T/payload" \
      && resp="$(gh api graphql --input "$T/payload" 2>"$T/err")" && [ -n "$(jq -r '.data.addPullRequestReviewThread.thread.id // empty' <<<"$resp" 2>/dev/null)" ]
    then added="$added${added:+, }$i"
    else REFUSED="$REFUSED$i,"; r="$(tr '\n' ' ' < "$T/err" | sed 's/ *$//')"; echo "the comment for $i was not added: ${r:-GitHub returned no comment}" >> "$T/refusals"
    fi
  done < "$T/index"
  [ "$REFUSED" = , ] || render
  if [ "$KIND" = lead ]; then
    failtext() { cat "$T/refusals"; failed "the report's text was not added to your pending review $PNAME: $1. Comments added: ${added:-none}"; }
    # read again: the text can have changed since the checks, and an update of a submitted review would edit it in public
    now="$(mypending)" || failtext "its text could not be read"
    now="$(head -1 <<<"$now")"
    [ "$(jq -r .id <<<"$now")" = "$PID" ] || failtext "it is no longer pending"
    jq -n --argjson now "$now" --rawfile body "$T/body" \
      '{query: "mutation($input: UpdatePullRequestReviewInput!) { updatePullRequestReview(input: $input) { pullRequestReview { id } } }",
        variables: {input: {pullRequestReviewId: $now.node, body: ((if ($now.body | test("\\S")) then $now.body + "\n\n---\n\n" else "" end) + ($body | rtrimstr("\n")))}}}' > "$T/payload" \
      || failtext "it could not be built"
    resp="$(gh api graphql --input "$T/payload" 2>"$T/err")" && [ -n "$(jq -r '.data.updatePullRequestReview.pullRequestReview.id // empty' <<<"$resp" 2>/dev/null)" ] \
      || failtext "$(tr '\n' ' ' < "$T/err" | sed 's/ *$//')"
  fi
  did="added"
  [ "$KIND" = lead ] || [ -n "$added" ] || did="nothing was added"
  echo "$did to your pending review $PNAME on PR #$PR"
  [ "$SHA" = "$HEAD" ] || echo "the PR has moved on: its head is now $HEAD, and the report reviewed $SHA"
  if [ "$KIND" = lead ]; then echo "inline comments: $NIN; findings in the body only: $NBODY"
  else echo "inline comments: $NIN; findings not added: $NBODY"
  fi
  [ "$inline" = 1 ] || echo "no inline comments: $why"
  cat "$T/refusals"
  [ -z "${SKIP//,/}" ] || echo "skipped, the pending review already states them: $(tr ',' ' ' <<<"$SKIP" | sed 's/^ *//; s/ *$//')"
  [ -z "$pictures" ] || echo "$pictures"
  if [ "$KIND" = lead ]; then [ -z "$left" ] || echo "the hidden plain-vs-lane line was left out: $left"
  else notadded
  fi
  echo "it is visible only to you until you submit it in the GitHub UI"
  exit 0
fi

if [ "$KIND" = frame ] && [ "$NIN" = 0 ]; then
  echo "no pending review was created on PR #$PR: no finding gets a comment"
  [ "$inline" = 1 ] || echo "no inline comments: $why"
  notadded
  exit 0
fi
: > "$T/comments"
while IFS=$'\t' read -r p n f _; do
  [ -n "$p" ] || continue
  jq -nc --arg p "$p" --argjson n "$n" --rawfile b "$f" '{path: $p, line: $n, side: "RIGHT", body: $b}' >> "$T/comments" || die "an inline comment could not be built"
done < "$T/index"
jq -n --arg sha "$AT" --rawfile body "$T/body" --slurpfile c "$T/comments" \
  '{commit_id: $sha, body: ($body | rtrimstr("\n"))} + (if ($c | length) > 0 then {comments: $c} else {} end)' > "$T/payload" \
  || die "the review could not be built"

if ! resp="$(gh api --method POST "repos/$REPO/pulls/$PR/reviews" --input "$T/payload" 2>"$T/err")"; then
  failed "the pending review was not created — $(tr '\n' ' ' < "$T/err" | sed 's/ *$//')"
fi
id="$(jq -r '.id // empty' <<<"$resp" 2>/dev/null)"; url="$(jq -r '.html_url // empty' <<<"$resp" 2>/dev/null)"
echo "posted pending review ${id:-?} on PR #$PR at $AT${url:+: $url}"
if [ "$KIND" = frame ]; then
  [ "$SHA" = "$HEAD" ] || echo "the PR has moved on: its head is now $HEAD, and the report reviewed $SHA"
  echo "inline comments: $NIN; findings not added: $NBODY"
else
  [ "$SHA" = "$HEAD" ] || echo "the PR has moved on: its head is now $HEAD, and this review sits on $SHA"
  echo "inline comments: $NIN; findings in the body only: $NBODY"
fi
[ "$inline" = 1 ] || echo "no inline comments: $why"
[ -z "$pictures" ] || echo "$pictures"
[ "$KIND" != frame ] || notadded
[ -z "$left" ] || echo "the hidden plain-vs-lane line was left out: $left"
echo "it is visible only to you until you submit it in the GitHub UI"
