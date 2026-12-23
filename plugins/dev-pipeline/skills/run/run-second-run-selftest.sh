#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-second-run-selftest.sh — run.sh scenario slice: a ticket whose earlier run already merged a record.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-second-run-selftest] a second run of a ticket that has an earlier merged record"

KEY=42
REC=docs/plans/main-42-decisions.md
PLAN=docs/plans/main-42-plan.md
OLD_ROW='| D-1 | a | from the earlier run |'
NEW_ROW='| D-1 | a | b |'
merge_earlier() { # the base gains the record and the plan of an earlier run: the receipt with another resolution, squash-merged
  mkdir -p "$d/main/docs/plans"
  sed "s/^$NEW_ROW/$OLD_ROW/" "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/main/$REC"
  printf -- '# Plan\n\n- [x] 1.1 the earlier work (src/a.spec.ts) [AC-1]\n' > "$d/main/$PLAN"
  git -C "$d/main" add docs/plans && git -C "$d/main" commit -qm "feat: the earlier run" && git -C "$d/main" push -q origin main 2>/dev/null
}
clear_earlier() { git -C "$d/main" rm -q "$REC" "$PLAN" && git -C "$d/main" commit -qm "release: v1.0.0" && git -C "$d/main" push -q origin main 2>/dev/null; }
branch_first() { git -C "$d/origin.git" log --format=%H --reverse main..second-shift/42 | head -n 1; }
builds_from_own() { # builds_from_own <case> <the build's prompt number>
  local first; first="$(branch_first)"
  [ -n "$first" ] && grep -q "record baseline: $first" <<<"$OUT" \
    && ok "($1) the baseline is the branch's own record commit" || bad "($1) want $first, got: $(grep 'record baseline' <<<"$OUT")"
  grep -qF "$NEW_ROW" "$FAKE_GH/prompt-$2.txt" 2>/dev/null && ! grep -qF "$OLD_ROW" "$FAKE_GH/prompt-$2.txt" \
    && ok "($1) the build is handed the new receipt, not the earlier record" || bad "($1) the prompt's row: $(grep -F "${NEW_ROW% b |}" "$FAKE_GH/prompt-$2.txt" 2>/dev/null | tr '\n' '|')"
}

fixture sr-kept; merge_earlier; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(sr-kept) the earlier record is still on the base"
builds_from_own sr-kept 1
[ "$(git -C "$d/origin.git" show --no-renames --format= --name-status "$(branch_first)" | tr '\t\n' ' |')" = "M $REC|D $PLAN|" ] \
  && ok "(sr-kept) the record commit rewrites the record and removes the earlier plan" || bad "(sr-kept) the record commit: $(git -C "$d/origin.git" show --no-renames --format= --name-status "$(branch_first)" | tr '\t\n' ' |')"

fixture sr-cleared; merge_earlier; clear_earlier; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(sr-cleared) the earlier record was deleted from the base"
builds_from_own sr-cleared 1

# a record with acceptance criteria and a build that writes no plan: red, whatever plan the base carries
fixture sr-plan "- true"
awk '/^## Checks$/ { print "## Test intent\n\nACs: AC-1\n\nAC-1: the worker stops after three tries\n" } { sub(/^Receipt: v3$/, "Receipt: v4"); print }' \
  "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/v4" && mv "$d/v4" "$d/main/.claude/pipeline-state/42-ledger.md"
merge_earlier; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(sr-plan) a build that writes no plan, with the earlier plan on the base"
grep -q 'terminal: checks-red-spent — plan coverage red' <<<"$OUT" \
  && ok "(sr-plan) the earlier plan does not count as this build's" || bad "(sr-plan) $(grep -E 'plan coverage|terminal' <<<"$OUT" | tr '\n' '|')"

# a resume of the second run reads the record off its own branch, with the receipt gone
fixture sr-resume; merge_earlier; printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1
expect rounds-spent "(sr-resume) the second run's first launch"
rm -f "$d/main/.claude/pipeline-state/42-ledger.md"; : > "$FAKE_GH/calls"; printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --resume
expect approved "(sr-resume) a resume of the second run"
builds_from_own sr-resume 1

# a pushed branch that only inherits the earlier record has none of its own: the receipt is committed on it
fixture sr-inherited; merge_earlier
git -C "$d/main" checkout -q -b second-shift/42; echo z > "$d/main/src/z.ts"; git -C "$d/main" add src/z.ts; git -C "$d/main" commit -qm "a hand commit"
git -C "$d/main" push -q origin second-shift/42 2>/dev/null; git -C "$d/main" checkout -q main; git -C "$d/main" branch -q -D second-shift/42
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(sr-inherited) a pushed branch with no record commit of its own"
! grep -q 'record: already committed' <<<"$OUT" && grep -qF "$NEW_ROW" "$FAKE_GH/prompt-1.txt" 2>/dev/null \
  && ok "(sr-inherited) the receipt is what the build is handed" || bad "(sr-inherited) $(grep 'record' <<<"$OUT" | tr '\n' '|')"

# the base moves into the branch's files while the run waits: the clean rebase keeps the branch's own record commit
fixture sr-rebase; merge_earlier; printf 'l1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\n' > "$d/main/work.txt"; git -C "$d/main" add work.txt; git -C "$d/main" commit -qm "base: work.txt"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-needs-work-move-base\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(sr-rebase) the base moves into the second run's files"
grep -q "record baseline [0-9a-f]* -> $(branch_first)" <<<"$OUT" && ! grep -qF "$OLD_ROW" "$FAKE_GH/prompt-3.txt" \
  && ok "(sr-rebase) the baseline follows the branch's own record commit" || bad "(sr-rebase) $(grep -E 'staleness|terminal' <<<"$OUT" | tr '\n' '|')"

same_refused() { # same_refused <case>
  expect env-receipt-invalid "($1) the receipt of an earlier, merged run"
  [ "$RC" -eq 3 ] && grep -q 'already merged' <<<"$OUT" && grep -q 'run /intake-toolkit:intake 42 again' <<<"$OUT" \
    && ok "($1) exits 3 and says to run intake again" || bad "($1) rc=$RC: $(grep 'terminal' <<<"$OUT" | tr '\n' '|')"
  [ "$(tr '\n' ' ' < "$FAKE_GH/labels")" = "ready-for-dev opus " ] && [ ! -e "$FAKE_GH/issue-comments" ] && [ ! -e "$FAKE_GH/calls" ] && [ ! -d "$d/wt/42" ] \
    && ! git -C "$d/origin.git" rev-parse -q --verify refs/heads/second-shift/42 >/dev/null \
    && ok "($1) the queue label is unchanged, nothing is written or spawned" || bad "($1) labels: $(tr '\n' ' ' < "$FAKE_GH/labels")"
}
fixture sr-same; mkdir -p "$d/main/docs/plans"; cp "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/$REC"
git -C "$d/main" add docs/plans; git -C "$d/main" commit -qm "feat: the earlier run"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; same_refused sr-same
# the record on the base as a consumer's formatter left it: padded cells
fixture sr-padded; mkdir -p "$d/main/docs/plans"; sed "s/^$NEW_ROW/${NEW_ROW% b |} b          |/" "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/main/$REC"
git -C "$d/main" add docs/plans; git -C "$d/main" commit -qm "feat: the earlier run"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; same_refused sr-padded

requeue() { # requeue <the build and review plan>: the ticket is queued again, with the earlier branch gone and its PR closed
  git -C "$d/main" worktree remove --force "$d/wt/42" 2>/dev/null; git -C "$d/main" branch -q -D second-shift/42 2>/dev/null
  git -C "$d/main" push -q origin --delete second-shift/42 2>/dev/null
  rm -f "$FAKE_GH/calls" "$FAKE_GH/issue-comments"; : > "$FAKE_GH/prs"; echo '[]' > "$FAKE_GH/comments.json"
  printf 'ready-for-dev\nopus\n' > "$FAKE_GH/labels"; printf '%b' "$1" > "$FAKE_CLAUDE_PLAN"
}
# the earlier run's build added a row, so the merged record is not the receipt that run was launched from
fixture sr-edited; printf 'build-pr-add-row\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sr-edited) the earlier run"
git -C "$d/main" fetch -q origin; git -C "$d/main" merge -q --squash origin/second-shift/42 >/dev/null 2>&1; git -C "$d/main" commit -qm "feat: the earlier run"; git -C "$d/main" push -q origin main 2>/dev/null
[ "$CASE_ON" -eq 0 ] || grep -q 'added by the build' "$d/main/$REC" && ok "(sr-edited) the merged record carries the build's row" || bad "(sr-edited) the merged record has no added row"
requeue 'build-pr\nreview-approve\n'; run_case "$d"; same_refused sr-edited
git -C "$d/main" rm -q "$REC"; git -C "$d/main" commit -qm "release: v1.0.0"; git -C "$d/main" push -q origin main 2>/dev/null
requeue 'build-pr\nreview-approve\n'; run_case "$d"; same_refused "sr-edited, cleared from the base"
# intake done again: the new receipt runs, also when its first launch was abandoned
sed "s/^$NEW_ROW/${NEW_ROW% b |} from the new intake |/" "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/new" && mv "$d/new" "$d/main/.claude/pipeline-state/42-ledger.md"
requeue 'build-pr\nreview-needs-work\n'; run_case "$d" --max-rounds 1; expect rounds-spent "(sr-edited) a new receipt is accepted"
requeue 'build-pr\nreview-approve\n'; run_case "$d"; expect approved "(sr-edited) a new launch from the same new receipt is accepted"

# the earlier PR is merged, and its branch is still on origin: the same run, whatever the merge style
keep_branch() { # keep_branch <case> <how main takes the branch>: an earlier run, its merge, and a new receipt on disk that must not be read
  fixture "$1"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "($1) the earlier run"
  [ "$CASE_ON" -eq 1 ] || return 0
  local first; first="$(branch_first)"; echo "$first" > "$d/first"
  git -C "$d/main" fetch -q origin
  case "$2" in
    # the merge's message as GitHub writes it from a PR description
    squash) git -C "$d/main" merge -q --squash origin/second-shift/42 >/dev/null; git -C "$d/main" commit -qm "feat: the earlier run" -m "Closes #$KEY" ;;
    *)      git -C "$d/main" merge -q "$2" -m "Merge the earlier run" -m "Closes #$KEY" origin/second-shift/42 ;;
  esac
  git -C "$d/main" push -q origin main 2>/dev/null
  git -C "$d/main" worktree remove --force "$d/wt/42" 2>/dev/null; git -C "$d/main" branch -q -D second-shift/42
  sed "s/^$NEW_ROW/${NEW_ROW% b |} from the new intake |/" "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/new" && mv "$d/new" "$d/main/.claude/pipeline-state/42-ledger.md"
  reopen
}
reopen() { rm -f "$FAKE_GH/calls" "$FAKE_GH/issue-comments"; : > "$FAKE_GH/prs"; echo '[]' > "$FAKE_GH/comments.json"; printf 'ready-for-dev\nopus\n' > "$FAKE_GH/labels"; }
same_run() { # same_run <case>: the branch's record is what the run reads, at the commit the earlier run made
  [ "$CASE_ON" -eq 1 ] || return 0
  grep -q 'record: already committed' <<<"$OUT" && grep -q "record baseline: $(cat "$d/first")" <<<"$OUT" \
    && grep -qF "$NEW_ROW" "$FAKE_GH/prompt-1.txt" && ! grep -qF 'from the new intake' "$FAKE_GH/prompt-1.txt" \
    && ok "($1) the record and its baseline are the branch's" || bad "($1) want $(cat "$d/first"): $(grep -E 'record|terminal' <<<"$OUT" | tr '\n' '|')"
}
for style in squash --no-ff --ff-only; do
  c="sr-branch-${style#--}"
  keep_branch "$c" "$style"
  # the first launch's build edits the record on top of the merged commits, and that edit is not the record commit
  printf 'build-pr-add-row\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1
  expect rounds-spent "($c) the merged branch is still on origin"; same_run "$c"
  rm -f "$FAKE_GH/calls"; printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --resume
  expect approved "($c) a resume on that branch"; same_run "$c, resumed"
done
# what other PRs changed on the base comes in with the merge, and none of it is this build's work
base_edit() { # base_edit <text>: another PR changes a test and the CI configuration on main
  echo "$1" > "$d/main/src/a.spec.ts"; mkdir -p "$d/main/.github"; echo "$1" > "$d/main/.github/ci.yml"
  git -C "$d/main" add src .github; git -C "$d/main" commit -qm "fix: another change (#$KEY)"; git -C "$d/main" push -q origin main 2>/dev/null
}
insec() { awk -v h="### $1" 'index($0, h) == 1 {on=1; next} /^###/{on=0} on && NF' "$(SD)/review-input-1.1.md" 2>/dev/null; }
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"specs","when":["src/**"],"commands":["false"]}]}}}' keep_branch sr-branch-base squash
[ "$CASE_ON" -eq 0 ] || base_edit one
printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1
expect rounds-spent "(sr-branch-base) other changes on the base are merged into the branch"
if [ "$CASE_ON" -eq 1 ]; then
  grep -q 'is merged into the branch' <<<"$OUT" && [ "$(git -C "$d/wt/42" show HEAD:src/a.spec.ts)" = one ] \
    && ok "(sr-branch-base) the branch has the base's change" || bad "(sr-branch-base) $(grep staleness <<<"$OUT" | tr '\n' '|')"
  [ "$(insec 'Existing test or snapshot expectations changed')" = "(none)" ] && [ "$(insec 'CI or check configuration edited')" = "(none)" ] \
    && [ "$(insec 'Configured lanes not run')" = specs ] \
    && ok "(sr-branch-base) the review input lists only the branch's own changes" || bad "(sr-branch-base) review input: $(tr '\n' '|' < "$(SD)/review-input-1.1.md")"
  base_edit two
fi
rm -f "$FAKE_GH/calls"; printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --resume
expect approved "(sr-branch-base) the base moves in files that only the base changed"
[ "$CASE_ON" -eq 0 ] || ! grep -q 'staleness:' <<<"$OUT" \
  && ok "(sr-branch-base) that move does not touch this branch's files" || bad "(sr-branch-base) $(grep staleness <<<"$OUT" | tr '\n' '|')"
# the base cannot be merged into that branch: the run stops, and the branch on origin is as it was
stopped_unmoved() { # stopped_unmoved <case> <what the terminal names>
  expect staleness-expired "($1)"; [ "$CASE_ON" -eq 1 ] || return 0
  [ "$(git -C "$d/origin.git" rev-parse second-shift/42)" = "$(cat "$d/tip")" ] && [ "$(git -C "$d/wt/42" rev-parse HEAD)" = "$(cat "$d/tip")" ] \
    && [ -z "$(git -C "$d/wt/42" status --porcelain)" ] && [ ! -e "$FAKE_GH/calls" ] && grep -q "terminal: staleness-expired — .*$2" <<<"$OUT" \
    && ok "($1) nothing is spawned and the branch is unmoved" || bad "($1) $(grep terminal <<<"$OUT" | tr '\n' '|')"
}
keep_branch sr-branch-conflict squash
if [ "$CASE_ON" -eq 1 ]; then
  git -C "$d/origin.git" rev-parse second-shift/42 > "$d/tip"
  echo other > "$d/main/work.txt"; git -C "$d/main" commit -qam "base: work.txt"; git -C "$d/main" push -q origin main 2>/dev/null
fi
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; stopped_unmoved sr-branch-conflict 'conflicts; merge by hand'
keep_branch sr-branch-cleared --no-ff
if [ "$CASE_ON" -eq 1 ]; then
  git -C "$d/origin.git" rev-parse second-shift/42 > "$d/tip"
  git -C "$d/main" rm -q "$REC"; echo other > "$d/main/work.txt"; git -C "$d/main" commit -qam "release: v1.0.0"; git -C "$d/main" push -q origin main 2>/dev/null
fi
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; stopped_unmoved sr-branch-cleared 'delete the branch second-shift/42'
# the earlier branch is gone and its commits are in the base: a fresh branch inherits them, and none is its own
for style in --no-ff --ff-only; do
  c="sr-gone-${style#--}"
  keep_branch "$c" "$style"; [ "$CASE_ON" -eq 0 ] || git -C "$d/main" push -q origin --delete second-shift/42 2>/dev/null
  printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
  expect approved "($c) the merged branch was deleted"
  [ "$CASE_ON" -eq 0 ] || { grep -q "record baseline: $(branch_first)" <<<"$OUT" && grep -qF 'from the new intake' "$FAKE_GH/prompt-1.txt"; } \
    && ok "($c) the build is handed the new receipt" || bad "($c) $(grep -E 'record|terminal' <<<"$OUT" | tr '\n' '|')"
done

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
