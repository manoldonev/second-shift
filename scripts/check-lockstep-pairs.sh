#!/usr/bin/env bash
# check-lockstep-pairs.sh — holds blocks that must exist in two or more files identical.
#
# A block stands between `LOCKSTEP-BEGIN <name>` and `LOCKSTEP-END <name>`. Each marker takes its whole
# line, after indentation and one comment opener (#, // or <!--). Everything after the token is the
# name, without a closing -->. Blocks under one name must match once each run of whitespace is one space. A name with one site fails, and so does a BEGIN or an END
# without its partner. A marker name inside a line of prose or code is no site. A marker that fills a
# line of a heredoc is one, so a selftest builds such a line from a variable.
#
# Usage: check-lockstep-pairs.sh [repo-root]     (default: the repo above scripts/)
# Exit code = number of failures, at most 100.
set -uo pipefail

ROOT="${1:-$(dirname "${BASH_SOURCE[0]}")/..}"
cd "$ROOT" || exit 99

# docs/plans/ is left out: a plan quotes a block as it was on its day. Ignored files are left out:
# agent worktrees hold old copies of every block.
FILES=()
while IFS= read -r f; do FILES+=("./$f"); done < <(
  git ls-files -z -co --exclude-standard -- . ':!docs/plans/' | xargs -0 grep -lIE 'LOCKSTEP-(BEGIN|END)' -- 2>/dev/null | sort -u)
[[ ${#FILES[@]} -gt 0 ]] || { echo "[lockstep] FAIL: no marker found under $ROOT"; exit 1; }

LC_ALL=C awk '
  function fail(msg) { print "[lockstep] FAIL: " msg; fails++ }
  function unclosed() { if (open) fail(at ": LOCKSTEP-BEGIN " name " is never closed"); open = 0 }
  FNR == 1 { unclosed(); file = substr(FILENAME, 3) }
  {
    line = $0
    sub(/^[ \t]*((#+|\/\/|<!--)[ \t]*)?/, "", line)
    if (line !~ /^LOCKSTEP-(BEGIN|END)([ \t]|$)/) { if (open) text = text " " $0; next }
    begins = line ~ /^LOCKSTEP-BEGIN/
    sub(/^LOCKSTEP-(BEGIN|END)[ \t]*/, "", line)
    sub(/[ \t]*(-->)?[ \t]*$/, "", line)
    if (begins) { unclosed(); open = 1; name = line; at = file ":" FNR; text = ""; next }
    if (!open || line != name) { unclosed(); fail(file ":" FNR ": LOCKSTEP-END " line " has no matching BEGIN"); next }
    open = 0
    gsub(/[ \t\r]+/, " ", text); sub(/^ /, "", text); sub(/ $/, "", text)
    if (!sites[name]++) { first[name] = text; where[name] = at }
    else if (text != first[name]) fail(name ": " where[name] " and " at " differ")
  }
  END {
    unclosed()
    for (n in sites) { names++; if (sites[n] == 1) fail(n ": only one site, " where[n]) }
    if (!names && !fails) fail("no marker found")
    print "[lockstep] " names + 0 " name(s) checked, " fails + 0 " failed"
    exit (fails > 100 ? 100 : fails)
  }' "${FILES[@]}"
