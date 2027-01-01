#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads RUN (run_case); expected lines hold literal backticks
# run-shared-text-selftest.sh — run.sh scenario slice: the text blocks that the two prompts take from the review and build
# skills. Every case runs a copy of the plugin in a folder shaped like the plugin cache, so an edit there is the only edit.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-shared-text-selftest] the prompts take their shared text from the skills of the installed copy"

PLUG="$T/cache/second-shift/dev-pipeline/1.0.0"
mkdir -p "$(dirname "$PLUG")" && cp -R "$SCRIPT_DIR/../.." "$PLUG"
PLUG="$(cd "$PLUG" && pwd)"   # as run.sh spells it: a TMPDIR that ends in a slash puts a double one in $T
RUN="$PLUG/skills/run/run.sh"
REVIEW="$PLUG/skills/review/SKILL.md"; BUILD="$PLUG/skills/build/SKILL.md"
REVIEW_BLOCKS="review-claim-expiry review-record-grounds review-dependency-read review-pause-and-ask review-row-reach outsider-definition review-outsider review-person-edit review-criterion-tests proof-without-change frame-scope review-later-round verdict-grammar review-risk kb-contributions verdict-style comment-authority author-text hidden-text"
skill_of() { if [ "$1" = build-reply ]; then printf '%s' "$BUILD"; else printf '%s' "$REVIEW"; fi; }
edit() { sed -E "$2" "$1" > "$T/edit.tmp" && cat "$T/edit.tmp" > "$1"; }   # edit <file> <sed script>
begin_re() { printf '^ *<!-- (SHARED|LOCKSTEP)-BEGIN %s -->$' "$1"; }
end_re() { printf '^ *<!-- (SHARED|LOCKSTEP)-END %s -->$' "$1"; }

# the sed of macOS 15 leaves out the line break of an inserted text that ends the script
for b in $REVIEW_BLOCKS build-reply; do
  edit "$(skill_of "$b")" "/$(end_re "$b")/i\\
\\   Added to $b.
"
done
cp "$REVIEW" "$T/review.md"; cp "$BUILD" "$T/build.md"
restore() { cp "$T/review.md" "$REVIEW"; cp "$T/build.md" "$BUILD"; }

# at <prompt> <block> <start of the line before> <start of the line after>: the block, as the skill has it less its
# indentation, stands in the prompt once, between those two lines (blank lines aside)
at() {
  sed -nE "/$(begin_re "$2")/,/$(end_re "$2")/p" "$(skill_of "$2")" | sed -e '1d;$d' -e 's/^   //' > "$T/want"
  grep -qx "Added to $2\." "$T/want" || { bad "($2) the edited skill has no added line"; return; }
  local why
  why="$(perl -e '
    my ($pf, $wf, $pre, $post) = @ARGV; local $/;
    open my $p, "<", $pf or die "no prompt\n"; open my $w, "<", $wf or die "no block\n";
    my ($t, $b) = ("\n" . <$p> . "\n", "\n" . <$w>);
    my $i = index($t, $b); if ($i < 0) { print "not there whole"; exit }
    if (index($t, $b, $i + 1) >= 0) { print "there twice"; exit }
    my @before = grep { /\S/ } split /\n/, substr($t, 0, $i); my @after = grep { /\S/ } split /\n/, substr($t, $i + length $b);
    print "after the line: ", substr($before[-1], 0, 80) if index($before[-1], $pre) != 0;
    print " before the line: ", substr($after[0], 0, 80) if index($after[0], $post) != 0;' "$1" "$T/want" "$3" "$4" 2>&1)"
  [ -z "$why" ] && ok "($2) reaches $(basename "$1") whole, once, at its place, with the added line" || bad "($2) in $(basename "$1"): $why"
}
review_blocks_at() { # review_blocks_at <prompt>: the blocks of every review
  at "$1" review-claim-expiry    "Read .claude/second-shift/review-context.md" "Your scratch directory is"
  at "$1" comment-authority      "If you cannot read the ticket, you cannot" "Read .claude/second-shift/review-context.md"
  at "$1" author-text            "Search and read files with" "Read an issue or PR comment"
  at "$1" hidden-text            "The PR's base branch is" ""
  at "$1" review-record-grounds  "Added to hidden-text." "A diff can rely on a dependency"
  at "$1" review-dependency-read "Added to review-record-grounds." "Read the decision record at"
  at "$1" review-pause-and-ask   "Read the decision record at" 'A `user-answered` or `ticket-sourced` row can say where'
  at "$1" review-row-reach       "Added to review-pause-and-ask." "A row can name a deferred"
  at "$1" outsider-definition    "A row can name a deferred" "A path on which this PR lets an outsider"
  at "$1" review-outsider        "Added to outsider-definition." "Dispatch no other reviewer."
  at "$1" review-person-edit     "Search the head for each path" "For each criterion of the ticket"
  at "$1" review-criterion-tests "Added to review-person-edit." "A proof that a test fails without the change"
  at "$1" proof-without-change   "Added to review-criterion-tests." "## The build's account"
  at "$1" verdict-grammar        'Your `reviewed-by:` line is' "Give the PR a risk level."
  at "$1" review-risk            "Added to verdict-grammar." "Knowledge-base contributions: when"
  at "$1" kb-contributions       "Added to review-risk." "Write the verdict for the human"
  at "$1" verdict-style          "Added to kb-contributions." "## CI on the PR"
}

# ---- two rounds: the edited text of each block is what the sessions get ----
fixture sent; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect approved "a run of the cached copy, two rounds"
g="$FAKE_GH"
review_blocks_at "$g/prompt-2.txt"
review_blocks_at "$g/prompt-4.txt"
at "$g/prompt-4.txt" review-later-round "This PR already has a lane verdict." "Write your verdict to"
for p in 1 3; do at "$g/prompt-$p.txt" proof-without-change "A test double of a dependency" "Before you write a comment that claims a UI library"
  at "$g/prompt-$p.txt" comment-authority "Fetch it with exactly" "Do not merge."; done
at "$g/prompt-3.txt" build-reply "Address the review below:" "The following decisions were settled"
! grep -q 'In a later review, read the PR.s earlier lane verdicts last\|Added to review-later-round' "$g/prompt-2.txt" && ok "the first review has no later-round block" || bad "the first review carries the later-round block"
! grep -q 'Added to build-reply\|build: reply' "$g/prompt-1.txt" && ok "the first build has no build-reply block" || bad "the first build carries the build-reply block"
! grep -qE '(SHARED|LOCKSTEP)-(BEGIN|END)' "$g/prompt-1.txt" "$g/prompt-2.txt" "$g/prompt-3.txt" "$g/prompt-4.txt" && ok "no prompt carries a marker line" || bad "a marker line reached a prompt"

# ---- a damaged copy is refused before the claim, whichever block is damaged ----
refused() { # refused <block> <the damage> [run.sh args]
  local b="$1" what="$2"; shift 2
  run_case "$d" "$@"
  [ "$TERM_SLUG" = env-shared-text ] && [ "$RC" -eq 2 ] && grep -qF "'$b' in $PLUG/skills/run/../" <<<"$OUT" \
    && [ "$(cat "$FAKE_GH/labels")" = "$labels" ] && [ ! -e "$FAKE_GH/issue-comments" ] && [ ! -e "$FAKE_GH/calls" ] \
    && ok "$what: env-shared-text, exit 2, names $b, nothing claimed" \
    || bad "$what: slug=$TERM_SLUG rc=$RC labels=$(tr '\n' ' ' < "$FAKE_GH/labels") $(printf '%s\n' "$OUT" | grep 'terminal: ' | head -n 1)"
  restore
}
fixture damaged; labels="$(cat "$FAKE_GH/labels")"
for b in $REVIEW_BLOCKS build-reply; do edit "$(skill_of "$b")" "/$(end_re "$b")/d"; refused "$b" "no end marker"; done
b=verdict-style
edit "$REVIEW" "/$(begin_re $b)/d"; refused $b "no begin marker"
edit "$REVIEW" "/$(begin_re $b)/,/$(end_re $b)/{/<!-- /!d;}"; refused $b "no text"
sed -nE "/$(begin_re $b)/,/$(end_re $b)/p" "$T/review.md" >> "$REVIEW"; refused $b "the block twice"
rm "$REVIEW"; refused review-claim-expiry "no review skill"
rm "$BUILD"; refused build-reply "no build skill"
rm "$BUILD"; refused build-reply "no build skill, --handoff" --handoff

# ---- a copy damaged during the run: the prompt that lost its block starts no session ----
cat > "$T/bin/claude-then-break" <<'EOF'
#!/usr/bin/env bash
# the fake claude; once the session of role $BREAK_AFTER has ended, the skill file $BREAK_FILE is gone
"$BREAK_CLAUDE" "$@"; rc=$?
case " $* " in *" 42-$BREAK_AFTER-"*) rm -f "$BREAK_FILE" ;; esac
exit "$rc"
EOF
chmod +x "$T/bin/claude-then-break"
export BREAK_CLAUDE="$T/bin/claude" BREAK_AFTER BREAK_FILE
broken_mid_run() { # broken_mid_run <role> <file> <block> <sessions started>
  BREAK_AFTER="$1"; BREAK_FILE="$2"; export RUN_CLAUDE="$T/bin/claude-then-break"
  printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
  run_case "$d"; restore
  [ "$TERM_SLUG" = env-shared-text ] && [ "$RC" -eq 2 ] && grep -qF "'$3' in " <<<"$OUT" && [ "$(cat "$FAKE_GH/calls")" = "$4" ] \
    && ok "the skill is lost after the first $1 session: env-shared-text, and the next session never starts" \
    || bad "the skill is lost after the first $1 session: slug=$TERM_SLUG rc=$RC sessions=$(cat "$FAKE_GH/calls" 2>/dev/null)"
}
fixture lost-review; broken_mid_run build "$REVIEW" verdict-style 1
fixture lost-build; broken_mid_run review "$BUILD" build-reply 2

# ---- the command that finds a path that a disk can open under a plain name, as the review skill has it ----
SD_MARK='<your scratch dir>'
found() { bash -c "${LOOK//$SD_MARK/$T}"; }   # found: its lines for the list $T/changed
LOOK="$(sed -n 's/^ *\(LC_ALL=C grep .*<your scratch dir>\/changed\)$/\1/p' "$REVIEW")"
{ printf 'M\t%s\n' docs/日本語.md docs/Документ.md docs/été.md .claude/settings.json src/a.ts; printf 'M\tdocs/%b.md\n' '\357\254\223'; } > "$T/changed"   # the last one is U+FB13
got="$(found)"; rc=$?
[ -n "$LOOK" ] && [ "$rc" -eq 1 ] && [ -z "$got" ] && ok "a list with none of the eleven characters: no line, exit 1" || bad "a list with none: rc=$rc [$got] command: $LOOK"
printf 'M\t.claude/%bx.md\n' '\305\277' '\342\204\252' '\303\237' '\341\272\236' '\357\254\200' '\357\254\201' '\357\254\202' '\357\254\203' '\357\254\204' '\357\254\205' '\357\254\206' > "$T/want"
cat "$T/want" >> "$T/changed"
got="$(found | sed 's/^[0-9]*://')"
[ "$(wc -l < "$T/want")" -eq 11 ] && [ "$got" = "$(cat "$T/want")" ] && ok "a path with any of the eleven characters is printed, and no other path" || bad "the eleven characters: $(tr '\n' '|' <<<"$got")"

echo "[run-shared-text-selftest] summary: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
