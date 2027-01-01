#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-verdict-selftest.sh — run.sh scenario slice: baseBranch, the clone's fetch setting, the commit
# status, minimized verdicts, the verdict grammar, rounds spent.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-verdict-selftest] baseBranch, the clone's fetch setting, the commit status, minimized verdicts, the verdict grammar, rounds spent"

# (bb) baseBranch: the lane forks from, targets and reviews against the configured branch, not the remote default
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"baseBranch":"develop"}' fixture bb
git -C "$d/main" switch -q -c develop && echo dev > "$d/main/src/dev-only.ts" && git -C "$d/main" add src/dev-only.ts && git -C "$d/main" commit -qm dev && git -C "$d/main" push -q -u origin develop 2>/dev/null && git -C "$d/main" switch -q main
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(bb) a run on a configured baseBranch"
git -C "$d/origin.git" merge-base --is-ancestor develop second-shift/42 && ok "(bb) the branch is cut from origin/develop" || bad "(bb) the branch does not contain origin/develop"
grep -q "gh pr create --draft --base develop" "$FAKE_GH/prompt-1.txt" && ok "(bb) the build opens its PR against develop" || bad "(bb) build prompt PR base: $(grep -o "against [^ ]*" "$FAKE_GH/prompt-1.txt")"
grep -q "base branch is develop" "$FAKE_GH/prompt-2.txt" && ok "(bb) the review diffs against develop" || bad "(bb) review prompt names no base"
bb_said="$(grep 'does not close this ticket' "$FAKE_GH/issue-comments")"
grep -q "'develop'" <<<"$bb_said" && grep -q "'main'" <<<"$bb_said" && grep -q 'by hand' <<<"$bb_said" && grep -q 'only when the unclaim workflow is on' <<<"$bb_said" \
  && ok "(bb) the closing comment names both branches and says the merge does not close the ticket" || bad "(bb) closing comment: $(tail -n 4 "$FAKE_GH/issue-comments" | tr '\n' '|')"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"baseBranch":"nope"}' fixture bb2
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-base-unreadable "(bb2) a configured baseBranch missing on origin refuses"
grep -qx ready-for-dev "$FAKE_GH/labels" && ! grep -qx in-progress "$FAKE_GH/labels" && [ ! -f "$FAKE_GH/calls" ] && ok "(bb2) refused before the claim, nothing spawned" || bad "(bb2) claimed or spawned on an unresolvable base"
fixture bb3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(bb3) no baseBranch"
grep -q "gh pr create --draft --base main" "$FAKE_GH/prompt-1.txt" && ok "(bb3) unset, the PR targets the remote default" || bad "(bb3) default PR base: $(grep -o "against [^ ]*" "$FAKE_GH/prompt-1.txt")"
grep -q ': approved ' "$FAKE_GH/issue-comments" && ! grep -q 'does not close this ticket' "$FAKE_GH/issue-comments" && ok "(bb3) on the default branch the closing comment says nothing about the merge" || bad "(bb3) closing comment: $(tail -n 4 "$FAKE_GH/issue-comments" | tr '\n' '|')"
fixture bb4; git -C "$d/origin.git" symbolic-ref HEAD refs/heads/gone; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(bb4) a remote that names no default branch"
grep -q ': approved ' "$FAKE_GH/issue-comments" && ! grep -q 'does not close this ticket' "$FAKE_GH/issue-comments" && grep -q 'origin names no default branch' <<<"$OUT" \
  && ok "(bb4) the closing comment says nothing about the merge, and the log says why" || bad "(bb4) log: $(grep -c 'names no default branch' <<<"$OUT"), comment: $(tail -n 4 "$FAKE_GH/issue-comments" | tr '\n' '|')"
# (bb5, bb6) the config is merged to develop and not yet to main. The blind sessions get develop's rules and never the record, also
# in a clone that does not track main
for c in bb5 bb6; do
  FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"notes"},"baseBranch":"develop"}' fixture "$c"
  git -C "$d/main" switch -q -c develop; echo DEVELOP-RULE > "$d/main/CLAUDE.md"; git -C "$d/main" add -f CLAUDE.md .claude/second-shift.config.json; git -C "$d/main" commit -qm config; git -C "$d/main" push -q -u origin develop 2>/dev/null
  if [ "$c" = bb6 ]; then
    git clone -q --single-branch -b develop "$d/origin.git" "$d/single" 2>/dev/null; cp -R "$d/main/.claude/pipeline-state" "$d/single/.claude/"; rm -rf "$d/main"; mv "$d/single" "$d/main"
    git -C "$d/main" config remote.origin.followRemoteHEAD never; git -C "$d/main" remote set-branches --add origin 'second-shift/*'
  fi
  printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "($c) a config that only develop has"
  for s in pass1 plain; do
    r="$(flag_of "$FAKE_GH/$s-args-1.txt" --append-system-prompt-file)"
    grep -q DEVELOP-RULE "$r" 2>/dev/null && grep -q '^+++ b/work.txt' "$FAKE_GH/$s-prompt-1.txt" && ! grep -q 'notes/\|^| D-1 ' "$FAKE_GH/$s-prompt-1.txt" \
      && ok "($c) the $s session gets develop's rules and not the record" || bad "($c) $s rules: $(cat "$r" 2>&1) diff: $(grep '^+++\|^Changed' "$FAKE_GH/$s-prompt-1.txt" 2>&1)"
  done
done

# (sb) a clone whose fetch setting covers only some branches is refused before the claim, and the command in the message clears it
single_branch() { # single_branch <branch>: the fixture's main checkout becomes a --single-branch clone of it
  git clone -q --single-branch -b "$1" "$d/origin.git" "$d/single" 2>/dev/null && cp -R "$d/main/.claude" "$d/single/.claude" && rm -rf "$d/main" && mv "$d/single" "$d/main"
}
sb_refused() { # sb_refused <id> <names the message must list> <arguments of set-branches --add -- origin>
  [ "$RC" -eq 2 ] && grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -e "$FAKE_GH/issue-comments" ] && [ ! -f "$FAKE_GH/calls" ] \
    && ok "($1) exit 2, still queued, no comment and no session" || bad "($1) rc=$RC labels=$(tr '\n' ' ' < "$FAKE_GH/labels") calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"
  sb_cmd="$(sed -n 's/.*terminal: env-fetch-refspec — .*run \(git -C .*\), then re-launch.*/\1/p' <<<"$OUT")"
  grep -qF "not $2:" <<<"$OUT" && [ "${sb_cmd##*--add -- origin }" = "$3" ] && ok "($1) the message names $2 and one command" || bad "($1) message: $(grep 'terminal: env' <<<"$OUT" | head -n 1)"
}
sb_fixed() { bash -c "$sb_cmd"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "($1) the same launch after the command"; }
fixture sb1; git -C "$d/main" push -q origin main:rel 2>/dev/null; single_branch rel
run_case "$d"; expect env-fetch-refspec "(sb1) a clone of one other branch"
sb_refused sb1 "second-shift/42 and main" 'second-shift/\* main'; sb_fixed sb1
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"baseBranch":"develop"}' fixture sb2
git -C "$d/main" push -q origin main:develop 2>/dev/null; single_branch main; git -C "$d/main" remote set-branches --add origin 'second-shift/*'
run_case "$d"; expect env-fetch-refspec "(sb2) only the configured baseBranch is not covered"
sb_refused sb2 "develop" "develop"; sb_fixed sb2
fixture sb3; single_branch main; run_case "$d"; expect env-fetch-refspec "(sb3) only the lane's branch is not covered"
sb_refused sb3 "second-shift/42" 'second-shift/\*'; sb_fixed sb3
# a name that a shell or git would read as more than a name: the command, as pasted, adds just that one
i=0; for x in "-o'" "a\$(>ran)"; do
  i=$((i+1)); FIXTURE_CONFIG="$(jq -n --arg p "$x/" '{tracker:{type:"github",branchPrefix:$p},paths:{plansDir:"docs/plans"}}')" fixture "sb3-odd$i"; single_branch main
  run_case "$d"; expect env-fetch-refspec "(sb3-odd$i) the prefix $x/"
  (cd "$d" && bash -c "$(sed -n 's/.*terminal: env-fetch-refspec — .*run \(git -C .*\), then re-launch.*/\1/p' <<<"$OUT")")
  [ "$(git -C "$d/main" config --get-all remote.origin.fetch)" = "+refs/heads/main:refs/remotes/origin/main"$'\n'"+refs/heads/$x/*:refs/remotes/origin/$x/*" ] && [ ! -e "$d/ran" ] \
    && ok "(sb3-odd$i) the command adds the lane's branches and nothing else" || bad "(sb3-odd$i) $(git -C "$d/main" config --get-all remote.origin.fetch) $(grep 'terminal: env' <<<"$OUT")"
done
fixture sb4; git -C "$d/main" remote remove origin; run_case "$d"; expect env-remote-unreadable "(sb4) a repo with no origin keeps its own refusal"
# followRemoteHEAD=never: git 2.48 and later would create the local origin/HEAD on a fetch, which an older git does not
default_develop() { # the remote's default becomes develop, one commit ahead of main
  git -C "$d/main" switch -q -c develop && echo dev > "$d/main/src/dev-only.ts" && git -C "$d/main" add src/dev-only.ts && git -C "$d/main" commit -qm dev \
    && git -C "$d/main" push -q origin develop 2>/dev/null && git -C "$d/main" switch -q main && git -C "$d/origin.git" symbolic-ref HEAD refs/heads/develop
}
fixture sb5; default_develop; single_branch main; git -C "$d/main" config remote.origin.followRemoteHEAD never
run_case "$d"; expect env-fetch-refspec "(sb5) no baseBranch, and the remote's default is not in the clone"
sb_refused sb5 "second-shift/42 and develop" 'second-shift/\* develop'; sb_fixed sb5
git -C "$d/origin.git" merge-base --is-ancestor develop second-shift/42 && grep -q "gh pr create --draft --base develop" "$FAKE_GH/prompt-1.txt" \
  && ok "(sb5) the run forks from and targets the branch that the message named" || bad "(sb5) PR base: $(grep -o "against [^ ]*" "$FAKE_GH/prompt-1.txt")"
fixture sb6; single_branch main; git -C "$d/main" remote set-head origin main; git -C "$d/main" remote set-branches --add origin 'second-shift/*'
git -C "$d/origin.git" branch develop main; git -C "$d/origin.git" symbolic-ref HEAD refs/heads/develop
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sb6) a local origin/HEAD on a covered branch is the base, and the remote's default is not asked for"
grep -q "gh pr create --draft --base main" "$FAKE_GH/prompt-1.txt" && ok "(sb6) the PR targets the local origin/HEAD" || bad "(sb6) PR base: $(grep -o "against [^ ]*" "$FAKE_GH/prompt-1.txt")"
fixture sb7; default_develop; git -C "$d/main" push -q origin main:rel 2>/dev/null; single_branch rel; git -C "$d/main" config remote.origin.followRemoteHEAD never
git -C "$d/main" remote set-branches --add origin 'second-shift/*' main; git -C "$d/main" fetch -q origin 2>/dev/null
git -C "$d/main" remote set-branches --add origin develop; git -C "$d/origin.git" branch -q -D rel   # the fetch now fails on the deleted branch
run_case "$d"; expect env-base-unreadable "(sb7) a default branch that the fetch cannot bring refuses, with origin/main present"
grep -q "default branch is 'develop'" <<<"$OUT" && grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -f "$FAKE_GH/calls" ] && ok "(sb7) the message names it, before the claim" || bad "(sb7) $(grep 'terminal: env' <<<"$OUT" | head -n 1)"

# (cs) the bound verdict is posted as the second-shift/review commit status on the sha it names
fixture cs1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(cs1) an approved run"
cs_head="$(git -C "$d/origin.git" rev-parse second-shift/42)"
[ "$(wc -l < "$FAKE_GH/statuses" 2>/dev/null)" -eq 1 ] && grep -q "^operator $cs_head .*state=success .*context=second-shift/review .*description=approved at this head — see the verdict .*target_url=https://x/pr/7#verdict" "$FAKE_GH/statuses" \
  && ok "(cs1) success posted once on the reviewed head, linking the verdict comment" || bad "(cs1) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
grep -qx "status: second-shift/review=success on $cs_head" "$FAKE_GH/pr-body.md" && ok "(cs1) the run block names the posted status" || bad "(cs1) run block: $(grep status "$FAKE_GH/pr-body.md")"
fixture cs2; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(cs2) needs-work, then approve"
cs_l1="$(sed -n 1p "$FAKE_GH/statuses" 2>/dev/null)"; cs_l2="$(sed -n 2p "$FAKE_GH/statuses" 2>/dev/null)"
cs_r1="$(cut -d' ' -f2 <<<"$cs_l1")"; cs_r2="$(cut -d' ' -f2 <<<"$cs_l2")"
[ "$(wc -l < "$FAKE_GH/statuses" 2>/dev/null)" -eq 2 ] && grep -q 'state=failure .*description=needs-work at this head' <<<"$cs_l1" && grep -q 'state=success' <<<"$cs_l2" \
  && [ "$cs_r2" = "$(git -C "$d/origin.git" rev-parse second-shift/42)" ] && [ "$cs_r1" != "$cs_r2" ] \
  && ok "(cs2) failure on the needs-work head, success on the later approved head" || bad "(cs2) statuses: $(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null)"
fixture cs3; printf 'build-pr\nreview-approve-and-push\nreview-approve-and-push\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "(cs3) every verdict voided by a moved head"
[ ! -s "$FAKE_GH/statuses" ] && ok "(cs3) a verdict voided by a moved head posts no status" || bad "(cs3) statuses: $(cat "$FAKE_GH/statuses")"
fixture cs4; printf 'build-pr\nreview-approve-and-push\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(cs4) the second review binds"
[ "$(wc -l < "$FAKE_GH/statuses" 2>/dev/null)" -eq 1 ] && grep -q "^operator $(git -C "$d/origin.git" rev-parse second-shift/42) " "$FAKE_GH/statuses" && ok "(cs4) only the bound head gets the status, never the voided one" || bad "(cs4) statuses: $(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null)"
fixture cs5; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; echo 'gh: Validation Failed (HTTP 422)' > "$FAKE_GH/status-fail"; run_case "$d"
expect approved "(cs5) a failed status post leaves the terminal unchanged"
grep -q "^status: NOT posted (second-shift/review=success on $(git -C "$d/origin.git" rev-parse second-shift/42)) — gh: Validation Failed (HTTP 422)$" "$FAKE_GH/pr-body.md" && ok "(cs5) the failed post is reported in the run block" || bad "(cs5) run block: $(grep status "$FAKE_GH/pr-body.md")"
fixture cs6; printf 'build-pr\nreview-render-unavailable\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(cs6) render-unavailable"
grep -q 'state=failure' "$FAKE_GH/statuses" 2>/dev/null && ok "(cs6) a render-unavailable needs-work posts failure" || bad "(cs6) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
# (er) a review that cannot read the ticket, dispatch its design-fidelity reviewer or open its frames stops the run like one that cannot
# render: env-not-ready, no round spent, no BUILD spawned
for r in ticket-unreadable seat-unavailable frames-unlocatable; do
  fixture "er-$r"; printf 'build-pr\nreview-%s\nbuild-push-only\nreview-approve\n' "$r" > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(er) verdict: needs-work with reason: $r"
  [ ! -f "$FAKE_GH/prompt-3.txt" ] && grep -q "(reason: $r)" <<<"$OUT" && grep -q 'state=failure' "$FAKE_GH/statuses" 2>/dev/null \
    && ok "(er) $r: no second BUILD, the terminal names the reason, the needs-work posts failure" || bad "(er) $r: prompt-3 $([ -f "$FAKE_GH/prompt-3.txt" ] && echo spawned || echo absent), terminal: $(grep '^terminal' <<<"$OUT")"
done
grep -qF 'no single design file for a bare node id, or a frame that cannot be opened' <<<"$OUT" && grep -qF "add the design file's link to the ticket or a comment, or fix the Figma access, then --resume" <<<"$OUT" \
  && ok "(er) frames-unlocatable: the stop message names both causes and sends the operator to the ticket's link or the access, then --resume" || bad "(er) frames-unlocatable message: $(grep 'frames-unlocatable' <<<"$OUT" | tail -n 1)"

fixture nr1; printf 'build-pr\nreview-body\n' > "$FAKE_CLAUDE_PLAN"
FAKE_REVIEW_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.\n\n## Notes\n\n- decided: src/a.ts:1 — the change sits in src/a.ts — the ticket: "Do the thing in src/a.ts"' run_case "$d"
expect approved "(nr1) an approve with no rows section binds"
grep -q 'state=success' "$FAKE_GH/statuses" 2>/dev/null && grep -q '^verdict: approve$' "$FAKE_GH/pr-comment-bodies" \
  && ! grep -q '^## Decision record rows' "$FAKE_GH/pr-comment-bodies" && grep -qF -- '- decided: src/a.ts:1 — ' "$FAKE_GH/pr-comment-bodies" \
  && ok "(nr1) the scheduler posts it with its decided line and no rows section, and posts success" \
  || bad "(nr1) statuses=$(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null) posted=$(tr '\n' '|' < "$FAKE_GH/pr-comment-bodies" 2>/dev/null)"

# (rk) the risk line of the review's draft becomes a commit status on the reviewed head and a label on the PR
risk_posts() { grep 'context=second-shift/risk' "$FAKE_GH/statuses" 2>/dev/null; }
pr_labels() { sort "$FAKE_GH/pr-labels" 2>/dev/null | tr '\n' ' '; }
fixture rk1; printf 'build-pr\nreview-approve-risk-normal\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(rk1) an approve with a risk line"
[ "$(risk_posts)" = "operator $(git -C "$d/origin.git" rev-parse second-shift/42) -f state=success -f context=second-shift/risk -f description=normal — review: the call-2 reason, with \`code\` and a 'quote'" ] \
  && ok "(rk1) the level, the setter and the reason of the draft are on the reviewed head" || bad "(rk1) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
[ "$(pr_labels)" = "risk:normal " ] && grep -q '^- risk: normal — the call-2 reason' "$FAKE_GH/pr-comment-bodies" && ! grep -q '^risk: ' "$FAKE_GH/pr-body.md" \
  && ok "(rk1) the PR carries the label, and the line stays in the posted verdict" || bad "(rk1) labels: $(pr_labels) block: $(grep '^risk: ' "$FAKE_GH/pr-body.md")"
fixture rk2; printf 'build-pr\nreview-needs-work-risk-high\nbuild-push-only\nreview-approve-risk-low\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(rk2) a needs-work judged high, then an approve judged low"
rk_l1="$(risk_posts | sed -n 1p)"; rk_l2="$(risk_posts | sed -n 2p)"
[ "$(risk_posts | grep -c .)" -eq 2 ] && grep -q 'description=high — review: the call-2 ' <<<"$rk_l1" && grep -q 'description=low — review: the call-4 ' <<<"$rk_l2" \
  && [ "$(cut -d' ' -f2 <<<"$rk_l2")" = "$(git -C "$d/origin.git" rev-parse second-shift/42)" ] && [ "$(cut -d' ' -f2 <<<"$rk_l1")" != "$(cut -d' ' -f2 <<<"$rk_l2")" ] \
  && ok "(rk2) each reviewed head has the level of its own review" || bad "(rk2) risk statuses: $(risk_posts | tr '\n' '|')"
[ "$(pr_labels)" = "risk:high " ] && ok "(rk2) the later low review leaves the high label" || bad "(rk2) labels: $(pr_labels)"
risk_skipped() { # risk_skipped <id> <what the note says>: no level on the PR, one run-block line, and the review status posts as before
  [ -z "$(risk_posts)" ] && [ -z "$(pr_labels)" ] && grep -q "^risk: NOT written on .*$2" "$FAKE_GH/pr-body.md" && grep -q 'state=success .*context=second-shift/review' "$FAKE_GH/statuses" \
    && ok "($1) nothing is written, the run block says why, the review status posts" || bad "($1) statuses: $(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null) labels: $(pr_labels) block: $(grep '^risk: ' "$FAKE_GH/pr-body.md")"
}
fixture rk3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(rk3) an approve with no risk line"
risk_skipped rk3 'no single'
fixture rk4; printf 'build-pr\nreview-body\n' > "$FAKE_CLAUDE_PLAN"
FAKE_REVIEW_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.\n\n## Notes\n\n- risk: high — one\n- risk: low — two' run_case "$d"
expect approved "(rk4) an approve with two risk lines"; risk_skipped rk4 'no single'
fixture rk5; echo 'gh: Resource not accessible by integration (HTTP 403)' > "$FAKE_GH/pr-labels-fail"; printf 'build-pr\nreview-approve-risk-high\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect approved "(rk5) the PR's labels cannot be read"; risk_skipped rk5 'HTTP 403'

# (mv) once a verdict binds, the PR's earlier lane verdicts are minimized as outdated — never a notice, never a stranger's
mv_seed() { # a stranger's verdict-shaped comment and a lane notice, posted before the run
  jq '. + [{id:1,node_id:"N1",body:"verdict: needs-work\nreviewed: x",user:{login:"stranger",type:"User"},created_at:"2020-01-01T00:00:00Z",updated_at:"2020-01-01T00:00:00Z"},
           {id:2,node_id:"N2",body:"the head moved during the review; verdict: approve no longer binds",user:{login:"tester",type:"User"},created_at:"2020-01-01T00:00:00Z",updated_at:"2020-01-01T00:00:00Z"}]' \
    "$FAKE_GH/comments.json" > "$FAKE_GH/c.tmp" && mv "$FAKE_GH/c.tmp" "$FAKE_GH/comments.json"; }
fixture mv1; mv_seed; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(mv1) needs-work, then approve"
[ "$(cat "$FAKE_GH/minimized" 2>/dev/null)" = "operator N3" ] && ok "(mv1) the earlier needs-work is minimized; the bound approve, the notice and the stranger's are not" \
  || bad "(mv1) minimized: $(tr '\n' '|' < "$FAKE_GH/minimized" 2>/dev/null)"
fixture mv2; printf 'build-pr\nreview-two-verdicts\n' > "$FAKE_CLAUDE_PLAN"; FAKE_ORDER=needs-work,approve run_case "$d"; expect approved "(mv2) two verdicts in one window"
[ "$(cat "$FAKE_GH/minimized" 2>/dev/null)" = "operator N1" ] && ok "(mv2) the earlier verdict of the same window is minimized, the bound one is not" \
  || bad "(mv2) minimized: $(tr '\n' '|' < "$FAKE_GH/minimized" 2>/dev/null)"
fixture mv3; mv_seed; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve-and-push\nreview-approve-and-push\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "(mv3) the later verdicts voided by a moved head"
[ ! -s "$FAKE_GH/minimized" ] && ok "(mv3) a voided verdict minimizes nothing: the bound needs-work stays expanded" || bad "(mv3) minimized: $(tr '\n' '|' < "$FAKE_GH/minimized")"
fixture mv4; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; echo 'gh: Resource not accessible by integration (HTTP 403)' > "$FAKE_GH/minimize-fail"; run_case "$d"
expect approved "(mv4) a failed minimize leaves the terminal unchanged"
grep -q "state=success" "$FAKE_GH/statuses" 2>/dev/null && ok "(mv4) the commit status still posts" || bad "(mv4) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
grep -q "^verdicts: earlier ones NOT all minimized — comment 1 NOT minimized — gh: Resource not accessible by integration (HTTP 403)" "$FAKE_GH/pr-body.md" \
  && ok "(mv4) the failed minimize is one run-block line" || bad "(mv4) run block: $(grep verdicts "$FAKE_GH/pr-body.md")"
# (mv6) a lane build reply posted before the bound verdict is minimized with the earlier verdict
fixture mv6; mv_seed
jq '. + [{id:3,node_id:"N3",body:"build: reply\nB1 is fixed; N1 is wrong",user:{login:"tester",type:"User"},created_at:"2020-01-02T00:00:00Z",updated_at:"2020-01-02T00:00:00Z"}]' \
  "$FAKE_GH/comments.json" > "$FAKE_GH/c.tmp" && mv "$FAKE_GH/c.tmp" "$FAKE_GH/comments.json"
printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(mv6) a reply, a needs-work, then approve"
# each bound verdict runs the minimize, so the reply is minimized at the needs-work and again at the approve
[ "$(sort -u "$FAKE_GH/minimized" 2>/dev/null | tr '\n' ' ')" = "operator N3 operator N4 " ] && ok "(mv6) the earlier reply and needs-work are minimized; the bound approve, the notice and the stranger's are not" \
  || bad "(mv6) minimized: $(tr '\n' '|' < "$FAKE_GH/minimized" 2>/dev/null)"

# (vc) a verdict binds only when its own comment backs it. Each inconsistent body, drafted by both the review and its
# re-spawn: no status, no BUILD, the re-spawn told which rule broke, nothing posted on the PR, review-unbound
vc_case() { # vc_case <id> <build plan> <review plan> <rule>
  fixture "$1"; printf '%s\n%s\n%s\n' "$2" "$3" "$3" > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "($1) $3, twice"
  [ "$RC" -eq 5 ] && [ ! -s "$FAKE_GH/statuses" ] && [ "$(cat "$FAKE_GH/calls")" -eq 3 ] && [ ! -f "$FAKE_GH/prompt-4.txt" ] \
    && ok "($1) no status posted and no BUILD spawned" || bad "($1) rc=$RC calls=$(cat "$FAKE_GH/calls") statuses=$(cat "$FAKE_GH/statuses" 2>/dev/null)"
  grep -q '^## Your previous verdict did not bind' "$FAKE_GH/prompt-3.txt" && grep -qF -- "- $4" "$FAKE_GH/prompt-3.txt" && ! grep -q 'previous verdict did not bind' "$FAKE_GH/prompt-2.txt" \
    && ok "($1) the re-spawn prompt names the rule: $4" || bad "($1) prompt-3: $(grep -A3 'previous verdict' "$FAKE_GH/prompt-3.txt" | tr '\n' '|')"
  ! grep -q '^verdict:\|does not bind' "$FAKE_GH/pr-comment-bodies" 2>/dev/null && [ "$(jq length "$FAKE_GH/comments.json")" -eq 0 ] \
    && ok "($1) the scheduler rejects each draft before posting it: no verdict and no notice reach the PR" || bad "($1) posted: $(tr '\n' '|' < "$FAKE_GH/pr-comment-bodies" 2>/dev/null)"
  grep -qF "breaks the verdict grammar: $4" <<<"$OUT" && ok "($1) the miss names the failed rule" || bad "($1) miss: $(grep 'verdict grammar' <<<"$OUT" | head -n 1)"
}
vc_case vc1 build-pr review-bad-approve-blocker "approve with a blocker"
vc_case vc4 build-pr review-bad-needs-work-nofinding "needs-work with no finding"
grep -qF 'Bash(bash *verdict-check.sh*)' "$FAKE_GH/args-2.txt" && grep -q "^Before you post, check your draft: run 'bash .*/tools/verdict-check.sh " "$FAKE_GH/prompt-2.txt" \
  && grep -qx 'The verdict comment has these parts, in this order and nothing else:' "$FAKE_GH/prompt-2.txt" && ! grep -q 'LOCKSTEP-' "$FAKE_GH/prompt-2.txt" && ok "(vc4) the review may run the checker on its draft and is told to; the grammar reaches it without its markers" \
  || bad "(vc4) allowlist/prompt: $(grep -c 'verdict-check' "$FAKE_GH/prompt-2.txt")"
fixture vc5; printf 'build-pr\nreview-bad-approve-blocker\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(vc5) a rejected verdict, then a consistent approve from the re-spawn"
[ "$(wc -l < "$FAKE_GH/statuses" 2>/dev/null)" -eq 1 ] && grep -q 'state=success' "$FAKE_GH/statuses" && ok "(vc5) one status, from the verdict that binds" || bad "(vc5) statuses: $(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null)"
fixture vc6; printf 'build-pr-rm-record\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect verdict-uncheckable "(vc6) no record at the head to check the verdict against"
[ "$RC" -eq 1 ] && [ ! -s "$FAKE_GH/statuses" ] && [ "$(cat "$FAKE_GH/calls")" -eq 2 ] && grep -q '| verdict-uncheckable | 1 | none |' "$FAKE_GH/pr-body.md" \
  && ok "(vc6) exit 1, no status, no re-spawn, the run block names no verdict" || bad "(vc6) rc=$RC calls=$(cat "$FAKE_GH/calls") block=$(grep '| verdict-uncheckable' "$FAKE_GH/pr-body.md")"
fixture vc7; printf 'build-pr\nreview-needs-work-notes-reason\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(vc7) 'reason: render-unavailable' as prose under ## Notes is not the render reason: the needs-work goes to a BUILD"
# (vc8) a note gates: a needs-work whose only finding is a convention [note] binds, posts failure and starts round 2
fixture vc8; printf 'build-pr\nreview-needs-work-note-only\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(vc8) a note-only needs-work, a round-2 build, then approve"
[ "$(cat "$FAKE_GH/calls")" -eq 4 ] && grep -q 'state=failure' <<<"$(sed -n 1p "$FAKE_GH/statuses" 2>/dev/null)" && ! grep -q 'breaks the verdict grammar' <<<"$OUT" \
  && grep -qF -- '- [note] N1 src/a.ts:9 — the helper repeats a literal' "$FAKE_GH/prompt-3.txt" && grep -qF '  Fix: use the constant' "$FAKE_GH/prompt-3.txt" \
  && ok "(vc8) the note-only verdict binds with a failure status, and the round-2 build gets the note and its Fix line" || bad "(vc8) calls=$(cat "$FAKE_GH/calls") statuses=$(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null)"

# (kb) the review session writes the knowledge-base contributions itself, by the inclusion test review-context.md declares,
# and a verdict carrying them binds against the v3 record (its '## Knowledge source' answer included) the launch linted
fixture kb; printf 'build-pr\nreview-approve-kb\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(kb) an approve carrying the contributions block"
grep -qF "Knowledge-base contributions: when the repo's review-context.md has a \`## Knowledge-base contributions\` section, write a contributions block last in the verdict's \`## Notes\`." "$FAKE_GH/prompt-2.txt" \
  && grep -qF 'Apply the inclusion test that the section declares, as written, to every candidate, and list only the candidates that pass.' "$FAKE_GH/prompt-2.txt" && grep -qF 'Carry the whole list on every verdict' "$FAKE_GH/prompt-2.txt" \
  && ! grep -q "review-lead's report" "$FAKE_GH/prompt-2.txt" && ! grep -q 'LOCKSTEP-' "$FAKE_GH/prompt-2.txt" \
  && ok "(kb) the review prompt has the session apply the inclusion test itself and carry the whole list on every verdict" || bad "(kb) the contributions instruction is missing from the review prompt, or still reads review-lead's report"
[ "$(wc -l < "$FAKE_GH/statuses" 2>/dev/null)" -eq 1 ] && grep -q 'state=success' "$FAKE_GH/statuses" && jq -e '.[0].body | split("\n") | any(. == "Knowledge-base contributions:")' "$FAKE_GH/comments.json" >/dev/null \
  && ok "(kb) verdict-check binds the verdict with its contributions lines: one success status" || bad "(kb) statuses=$(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null)"

# (m) rounds spent
fixture m; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 2; expect rounds-spent "(m) two needs-work rounds"
[ "$RC" -eq 4 ] && ok "(m) rounds-spent exits 4" || bad "(m) rounds-spent exit $RC"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
