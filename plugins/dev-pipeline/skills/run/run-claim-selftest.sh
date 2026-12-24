#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-claim-selftest.sh — run.sh scenario slice: labels and claims, PR conventions, signals,
# design-provider tickets, session bounds.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-claim-selftest] labels and claims, PR conventions, signals, design-provider tickets, session bounds"

# (t) round-five parity: configured label names are WRITTEN, not just read; gh found on PATH;
#     an unreadable tracker fails closed; every usage slug
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/","labels":{"queue":"todo","claimed":"doing"}},"paths":{"plansDir":"docs/plans"}}' fixture t1
printf 'todo\nopus\n' > "$FAKE_GH/labels"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(t1) run with configured label names"
grep -qx doing "$FAKE_GH/labels" && ! grep -qx todo "$FAKE_GH/labels" && ok "(t1) the configured queue label was removed and the configured claimed label applied" || bad "(t1) labels after claim: $(tr '\n' ' ' < "$FAKE_GH/labels")"
fixture t2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
# RUN_GH unset, as in a consumer's shell: the fake sits on PATH as `gh`
OUT="$( cd "$d/main" && PATH="$T/bin:$PATH" env -u RUN_GH bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "(t2) a run that finds gh on PATH"
dis=$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$FAKE_GH/args-1.txt")
[[ ",$dis," == *',Bash(gh pr comment *--edit-last*),'* && ",$dis," == *',Bash(gh pr comment *--delete-last*),'* ]] \
  && ok "(t2) the build is denied gh pr comment --edit-last and --delete-last" || bad "(t2) build --disallowedTools: $dis"
fixture t3; : > "$FAKE_GH/state"; cat > "$T/bin/gh-dead" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue view" ] && [[ "\$*" == *state* ]]; then exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-dead"; RUN_GH="$T/bin/gh-dead" run_case "$d"; expect env-tracker-unreadable "(t3) an unreadable tracker is a refusal, never read as OPEN"
fixture t4; OUT="$( cd "$d/main" && bash "$RUN" 2>&1 )"; grep -q '^terminal: usage-missing-issue$' <<<"$OUT" && ok "(t4) usage-missing-issue slug" || bad "(t4) missing-issue slug absent"
OUT="$( cd "$d/main" && bash "$RUN" 42 --max-rounds 0 2>&1 )"; grep -q '^terminal: usage-max-rounds$' <<<"$OUT" && ok "(t4) usage-max-rounds slug" || bad "(t4) max-rounds slug absent"
OUT="$( cd "$d/main" && bash "$RUN" 42 --review-model sonnet 2>&1 )"; grep -q '^terminal: usage-review-model-basis$' <<<"$OUT" && ok "(t4) usage-review-model-basis slug" || bad "(t4) review-model-basis slug absent"

# (u) round-six parity: no blind body replace, staleness anchored at the branch point on re-entry,
# a dead review session, a failed marker post
fixture u1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-nobody" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "api repos/o/r/pulls/7" ]; then exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-nobody"; RUN_GH="$T/bin/gh-nobody" run_case "$d"; expect approved "(u1) run whose PR-body read fails"
[ ! -f "$FAKE_GH/pr-body.md" ] && grep -q 'NOT written' <<<"$OUT" && ok "(u1) an unreadable PR body is never replaced blind" || bad "(u1) body was PATCHed over an unread body"
fixture u3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(u3) first run"
( cd "$d/main" && git fetch -q origin && git reset -q --hard origin/main && echo moved >> work.txt && git add work.txt && git commit -qm "base moves onto the branch's file" && git push -q origin main ) 2>/dev/null
u3_head="$(git -C "$d/origin.git" rev-parse second-shift/42)"
printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect staleness-expired "(u3) on re-entry the base move since the BRANCH POINT is seen"; [ "$RC" -eq 7 ] && ok "(u3) [B12] staleness-expired exits 7" || bad "(u3) exit $RC"
grep -q 'the rebase onto [0-9a-f]* conflicts in: work.txt' <<<"$OUT" && [ "$(git -C "$d/origin.git" rev-parse second-shift/42)" = "$u3_head" ] && [ -z "$(git -C "$d/wt/42" status --porcelain 2>/dev/null)" ] \
  && ok "(u3) a conflicting rebase is aborted: the stop names the file, origin and the worktree are as they were" || bad "(u3) $(grep -E 'terminal|rebase' <<<"$OUT" | tr '\n' '|')"
# (u3r) a base move into the branch's file that git rebases cleanly goes on: the branch is rebased and pushed, and the
#       record baseline — in the PR body and in the next build's prompt — follows the rewritten record commit
FIXTURE_FILES=work.txt FIXTURE_BODY=$'a\nb\nc\nd\ne' fixture u3r; commit_record
first0="$(git -C "$d/origin.git" log --format=%H --diff-filter=A second-shift/42 -- docs/plans/main-42-decisions.md | tail -n 1)"
printf 'built-by: fake\n\nRecord baseline: %s\n' "${first0:0:12}" > "$FAKE_GH/live-body"
cat > "$T/bin/gh-body" <<EOF
#!/usr/bin/env bash
# the PR body as GitHub serves it: --jq .body reads it raw, a PATCH replaces it and is kept in order
if [ "\$1 \$2" = "api repos/o/r/pulls/7" ]; then cat "\$FAKE_GH/live-body"; exit 0; fi
if [ "\$1 \$2 \$3" = "api -X PATCH" ]; then for a in "\$@"; do case "\$a" in body=@*) cp "\${a#body=@}" "\$FAKE_GH/live-body"; { cat "\${a#body=@}"; echo '<!-- end of patch -->'; } >> "\$FAKE_GH/patches" ;; esac; done; fi
exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-body"; printf 'build-pr\nreview-needs-work-move-base\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
RUN_GH="$T/bin/gh-body" run_case "$d"; expect approved "(u3r) a clean rebase onto a base that moved into the branch's file does not stop the run"
first1="$(git -C "$d/origin.git" log --format=%H --diff-filter=A second-shift/42 -- docs/plans/main-42-decisions.md | tail -n 1)"
git -C "$d/origin.git" merge-base --is-ancestor main second-shift/42 && [ "$(git -C "$d/origin.git" show second-shift/42:work.txt | head -n 1)" = moved ] && [ "$first1" != "$first0" ] \
  && ok "(u3r) the branch on origin is rebased onto the moved base and its record commit is new" || bad "(u3r) origin: first $first0 -> $first1, work.txt line 1 '$(git -C "$d/origin.git" show second-shift/42:work.txt | head -n 1)'"
grep -qx "Record baseline: $first1" "$FAKE_GH/patches" && grep -qx "Record baseline: $first1" "$FAKE_GH/live-body" && grep -q "Commit $first1 is the record baseline" "$FAKE_GH/prompt-3.txt" \
  && ok "(u3r) the PR body's 'Record baseline:' line and the round-2 build prompt name the rebased record commit" || bad "(u3r) baseline: body $(grep 'Record baseline' "$FAKE_GH/live-body"), want $first1"
fixture u4; printf 'build-pr\nreview-crash\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "(u4) a review session that died is not a verdict"
fixture u5; cat > "$T/bin/gh-nocomment" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue comment" ]; then printf '\nPost "https://api.github.com/graphql": dial tcp 140.82.112.6:443: i/o timeout\nsecond line\n' >&2; exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-nocomment"; RUN_GH="$T/bin/gh-nocomment" run_case "$d"; expect env-claim-failed "(u5) a claim marker that could not be posted is a refusal"
[[ "$OUT" == *'[run] terminal: env-claim-failed — labels swapped but the claim marker could not be posted on #'*' (Post "https://api.github.com/graphql": dial tcp 140.82.112.6:443: i/o timeout) — re-entry would refuse'* ]] && [ "$RC" -eq 2 ] \
  && ok "(u5) the detail line names the first line of the failed comment's error output, exit 2" || bad "(u5) rc=$RC detail: $(grep 'terminal: env-claim-failed' <<<"$OUT")"
# (u5b) a failed label swap is named on the detail line. The error shape is GitHub's documented 403 for a token
#       without the permission (https://docs.github.com/en/rest/using-the-rest-api/troubleshooting-the-rest-api)
fixture u5b; cat > "$T/bin/gh-noswap" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue edit" ]; then echo 'HTTP 403: Resource not accessible by personal access token' >&2; exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-noswap"; RUN_GH="$T/bin/gh-noswap" run_case "$d"; expect env-claim-failed "(u5b) a label swap that fails is a refusal"
[[ "$OUT" == *'[run] terminal: env-claim-failed — could not swap ready-for-dev -> in-progress on #'*' (HTTP 403: Resource not accessible by personal access token); the queue label is left in place'* ]] \
  && ok "(u5b) the detail line names the write's error" || bad "(u5b) detail: $(grep 'terminal: env-claim-failed' <<<"$OUT")"
# (u6) a --resume that finds the claimed label but no lane marker posts one; a later launch without --resume re-enters on it
fixture u6; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-keeps-comments" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue comment" ] && [[ "\$5" == *'<!-- stage: lean-claimed -->'* ]]; then
  jq --arg b "\$5" --arg t "\$(date -u +%Y-%m-%dT%H:%M:%SZ)" '. + [{body:\$b,user:{login:"tester",type:"User"},created_at:\$t,updated_at:\$t}]' "\$FAKE_GH/comments.json" > "\$FAKE_GH/c.tmp" && mv "\$FAKE_GH/c.tmp" "\$FAKE_GH/comments.json"
fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-keeps-comments"; RUN_GH="$T/bin/gh-keeps-comments" run_case "$d" --resume; expect approved "(u6) --resume on a claim with no lane marker"
grep -q 'claim: posted the lane claim marker a --resume found missing' <<<"$OUT" && jq -e 'any(.[]; .body | test("(^|\n)<!-- stage: lean-claimed -->(\n|$)"))' "$FAKE_GH/comments.json" >/dev/null \
  && ok "(u6) the --resume run posted the lane claim marker" || bad "(u6) no marker posted: $(grep 'claim:' <<<"$OUT")"
printf 'review-approve\n' > "$FAKE_CLAUDE_PLAN"; ( cd "$d/main" && git fetch -q origin && git reset -q --hard origin/main )
RUN_GH="$T/bin/gh-keeps-comments" run_case "$d"
[ "$TERM_SLUG" != claimed-elsewhere ] && grep -q 'claim: re-entering a ticket the lane claimed' <<<"$OUT" \
  && ok "(u6) the next launch without --resume re-enters on the posted marker" || bad "(u6) the next launch: terminal $TERM_SLUG, $(grep 'claim' <<<"$OUT" | head -n 2)"
# (u6u) a --resume whose comment read fails cannot tell whether the marker is there: it refuses, writes nothing, spawns nothing
fixture u6u; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-nocomments-read" <<EOF
#!/usr/bin/env bash
if [ "\$1" = api ] && [[ "\$2" == */issues/*/comments ]]; then echo 'HTTP 502: Bad Gateway' >&2; exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-nocomments-read"; RUN_GH="$T/bin/gh-nocomments-read" run_case "$d" --resume; expect env-tracker-unreadable "(u6u) --resume with an unreadable comment list"
[ ! -s "$FAKE_GH/issue-comments" ] && [ ! -f "$FAKE_GH/calls" ] && ok "(u6u) no marker was posted and nothing was spawned" || bad "(u6u) comments: $(cat "$FAKE_GH/issue-comments" 2>/dev/null) calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"
fixture u6f; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; RUN_GH="$T/bin/gh-nocomment" run_case "$d" --resume; expect env-claim-failed "(u6f) a --resume whose missing marker cannot be posted is a refusal"
[[ "$OUT" == *'[run] terminal: env-claim-failed — --resume found no lane claim marker on #'*' and could not post one (Post "https://api.github.com/graphql": dial tcp 140.82.112.6:443: i/o timeout)'* ]] && [ ! -f "$FAKE_GH/calls" ] \
  && ok "(u6f) the detail names the comment's error and nothing was spawned" || bad "(u6f) detail: $(grep 'terminal: env-claim-failed' <<<"$OUT")"

# (v) round-seven parity: the build's gh grants, jira keys lowercased in the branch, the marker's
#     author filter, must-show absent is red, every lane named before the first diff
fixture v1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(v1) the build's gh grants"
grep -qx in-progress "$FAKE_GH/labels" && ! grep -qx ready-for-dev "$FAKE_GH/labels" && ok "(v1) the labels are swapped" || bad "(v1) labels: $(tr '\n' ' ' < "$FAKE_GH/labels")"
grep -q 'stage: lean-claimed' "$FAKE_GH/issue-comments" && ok "(v1) the claim marker is posted" || bad "(v1) no marker"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1)
granted() { # granted <command> [<allowlist>, default $bal]: a 'Bash(x)' rule matches exactly; each * in one matches any run
  # of characters, so 'Bash(x*)' matches by prefix and 'Bash(x * y *)' (#1048 D-3) by its words in order
  local r p s lit; IFS=, read -r -a r <<<"${2-$bal}"
  for p in ${r[@]+"${r[@]}"}; do   # empty when (v1) is not selected, which bash 3.2 calls unbound
    case "$p" in Bash\(*\)) p="${p#Bash(}"; p="${p%)}" ;; *) continue ;; esac
    case "$p" in *\**) ;; *) [ "$1" = "$p" ] && return 0; continue ;; esac
    lit="${p%%\**}"; [[ "$1" == "$lit"* ]] || continue; s="${1#"$lit"}"; p="${p#*\*}"
    while :; do case "$p" in
      *\**) lit="${p%%\**}"; p="${p#*\*}"; [[ "$s" == *"$lit"* ]] || continue 2; s="${s#*"$lit"}" ;;
      *) [[ "$s" == *"$p" ]] && return 0; continue 2 ;;
    esac; done
  done; return 1; }
dis=$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$FAKE_GH/args-1.txt")
granted "gh pr comment 12 --body-file f.md" && ok "(v1) the build is granted its reply, gh pr comment --body-file" || bad "(v1) reply not granted: $bal"
miss=""; for c in "gh api -X DELETE x" "gh pr merge 12" "gh issue edit 3 --add-label x"; do granted "$c" && miss="$miss [$c]"; done
[ -z "$miss" ] && ok "(v1) the build is granted no gh api, merge or issue edit" || bad "(v1) granted:$miss"
miss=""; for f in edit-last delete-last; do [[ ",$dis," == *",Bash(gh pr comment *--$f*),"* ]] || miss="$miss [--$f]"; done
[ -z "$miss" ] && ok "(v1) the build is denied gh pr comment --edit-last and --delete-last" || bad "(v1) deny rules missing:$miss · $dis"
[ "$(git -C "$d/origin.git" log --format=%an --reverse main..second-shift/42 | head -n 1)" = t ] && ok "(v1) [E3] the record commit carries the operator's git identity" || bad "(v1) [E3] record commit author: $(git -C "$d/origin.git" log --format=%an --reverse main..second-shift/42 | head -n 1)"
# every command of a piped or chained check is granted (each is checked on its own), a later one by its own text only,
# never one led by rm; the build may run its worktree's scripts, the review jq but not shasum
fixture vg $'- printf x | xargs -0 echo -e a,b\n- true && cat /dev/null\n- true && rm -rf a,b'; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(vg) piped and chained checks"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); ral=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-2.txt" | tail -n 1); wt=$(grep -A1 -x -- '--add-dir' "$FAKE_GH/args-1.txt" | sed -n 2p)
miss=""; for c in 'printf x' 'xargs -0 echo -e a,b' 'true' 'cat /dev/null' "bash $wt/t.sh"; do granted "$c" || miss="$miss [$c]"; done
granted 'jq -n 1' "$ral" || miss="$miss [review: jq -n 1]"
granted 'shasum x' "$ral" && miss="$miss [review granted: shasum x]"
for c in 'xargs rm x' 'cat /etc/passwd' 'cat /dev/null /etc/passwd' 'rm -rf x'; do granted "$c" && miss="$miss [granted: $c]"; done
[ -n "$wt" ] && [ -z "$miss" ] && ok "(vg) each command of a piped or chained check is granted by its own text, rm never; worktree scripts and the review's jq are, its shasum is not" || bad "(vg) allowlist wrong:$miss"
# a check led by NAME=value words is granted as the session sees it typed, and to the build alone; other values and names stay denied
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"RENDER_ENV=1 cp a b","smokeCommand":"true"}}}' fixture ve $'- SKIP_STRESS=1 bash -c true --jobs 10\n- ONE=1 TWO=2 true --all\n- LIST=a,b true --any' $'\n## Design\n\nDesign: none — a wording change, nothing renders\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ve) checks led by NAME=value words"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); ral=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-2.txt" | tail -n 1); miss=""
for c in 'SKIP_STRESS=1 bash -c true --jobs 10' 'ONE=1 TWO=2 true --all' 'RENDER_ENV=1 cp a b' 'bash -c true --jobs 10'; do granted "$c" || miss="$miss [$c]"; done
for c in 'SKIP_STRESS=2 bash -c true' 'OTHER=1 bash -c true' 'ONE=1 cat x' 'TWO=2 true --all'; do granted "$c" && miss="$miss [granted: $c]"; done
granted 'RENDER_ENV=1 cp a b' "$ral" && miss="$miss [review granted: RENDER_ENV=1 cp a b]"
[[ "$bal" == *LIST=* ]] && miss="$miss [a rule holds LIST=a,b]"
[ -z "$miss" ] && ok "(ve) the build is granted a NAME=value-led check as typed, the review is not, and no other value or name is" || bad "(ve) allowlist wrong:$miss"
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture v2
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
OUT="$( cd "$d/main" && bash "$RUN" GH-42 --build-model opus 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "(v2) jira key"
grep -q 'Fetch it with the getJiraIssue MCP tool' "$FAKE_GH/prompt-1.txt" && grep -q 'Pass it the fields summary, description and comment' "$FAKE_GH/prompt-1.txt" && grep -q 'Read it with the getJiraIssue MCP tool.*Pass it the fields summary, description and comment' "$FAKE_GH/prompt-2.txt" && ! grep -q 'gh issue view GH-42' "$FAKE_GH/prompt-1.txt" \
  && ok "(v2) #1048 D-5 D-19: under jira the build and review prompts name getJiraIssue as the ticket fetch, comments included" || bad "(v2) #1048 jira fetch: $(grep -i 'fetch' "$FAKE_GH/prompt-1.txt" | head -n 2 | tr '\n' '|')"
git -C "$d/origin.git" rev-parse -q --verify refs/heads/jdoe/gh-42 >/dev/null && ok "(v2) the jira key is lowercased in the branch name, as the adapter documents" || bad "(v2) branches: $(git -C "$d/origin.git" branch --list | tr '\n' ' ')"
fixture v3; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
jq '. + [{body:"<!-- run_id: x -->\n<!-- stage: lean-claimed -->",user:{login:"stranger",type:"User"},created_at:"2020-01-01T00:00:00Z",updated_at:"2020-01-01T00:00:00Z"}]' "$FAKE_GH/comments.json" > "$FAKE_GH/c.tmp" && mv "$FAKE_GH/c.tmp" "$FAKE_GH/comments.json"
run_case "$d"; expect claimed-elsewhere "(v3) a marker posted by another account is not the lane's claim"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"test {mustShow} = ok\"}}}" fixture v5 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(v5) route smoke: render, non-empty image, must-show satisfied"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture v6 "- true" $'\n## Design frames\n\n| RS | route | state | frame |\n| --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 |\n'
# the launch lint refuses this receipt from disk (#1022), so the smoke's own guard is reached the way a record the lint
# never saw reaches it: committed on the branch already
run_case "$d"; expect env-receipt-invalid "(v6) the same frames row in a receipt on disk is refused at launch"
grep -q 'receipt: ledger-lint: VIOLATION: malformed design frames row' <<<"$OUT" && ok "(v6) the refusal prints the lint's violation" || bad "(v6) violation not printed: $(grep 'receipt: ' <<<"$OUT" | head -n 3)"
commit_record; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "(v6) a frames row with no must-show value is red, never silently green (D-4)"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"true","extraLanes":[{"name":"e2e","when":["src/**"],"commands":["e2e-runner --all"]}]}}}' fixture v7 ""
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
grep -q 'e2e-runner --all' "$FAKE_GH/prompt-1.txt" && grep -q 'Bash(e2e-runner\*)' "$FAKE_GH/args-1.txt" && ok "(v7) a when-globbed lane is named in the round-1 prompt and allowlist before any diff exists" || bad "(v7) lane missing from the prompt or allowlist"
# JVM checks run through the build's own wrapper, at the root or in a subdirectory, composed with a frontend script
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"./mvnw -B -ntp checkstyle:check","test":"backend/gradlew -p backend test && npm run test"}}}' fixture v8 ""
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); miss=""
for c in './mvnw -B -ntp test' 'backend/gradlew -p backend compileJava' 'npm run test'; do granted "$c" || miss="$miss [$c]"; done
granted 'npm run lint' && miss="$miss [granted: npm run lint]"
[ -z "$miss" ] && ok "(v8) the build is granted ./mvnw and backend/gradlew by their first word, and the composed npm script by its text" || bad "(v8) allowlist wrong:$miss · $bal"
# a space inside quotes or after a backslash stays in the word, and the rule holds the word as typed
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"\"my api/gradlew\" -p \"my api\" test","typecheck":"A=\"x y\" ./gradlew test"}}}' fixture v9 ""
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); miss=""
granted '"my api/gradlew" -p "my api" build' || miss="$miss [\"my api/gradlew\" build]"
granted '"my other/tool" x' && miss="$miss [granted: \"my other/tool\" x]"
[[ "$bal" == *'Bash(y"'* ]] && miss="$miss [a rule starts with y\"]"
want=',Bash("my api/gradlew"*),Bash(./gradlew*),Bash(A="x y" ./gradlew*)'
[ -z "$miss" ] && [[ "$bal" == *"$want" ]] && ok "(v9) a quoted path is granted whole, and a quoted NAME=value word is skipped whole" || bad "(v9) allowlist wrong:$miss · $bal"
# <check> => <the rules it adds>
word_rules() { # word_rules <label> <text>, the table on stdin: every rule of the table's checks, in order and as exact text
  local c r chk="" want="" bal
  while IFS= read -r c; do r="${c##* => }"; chk="$chk${chk:+$'\n'}- ${c% => *}"; want="$want,$r"; done
  fixture "$1" "$chk"; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
  bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1)
  [ -n "$want" ] && [[ "$bal" == *"$want" ]] && ok "($1) $2" || bad "($1) want the end: $want · got: $bal"
}
word_rules v10 "each quoted or escaped form of the program is one word" <<'RULES'
CI=1 "my api/gradlew" test => Bash("my api/gradlew"*),Bash(CI=1 "my api/gradlew"*)
my\ api/gradlew -p my\ api test => Bash(my\ api/gradlew*)
'my api/chk' x => Bash('my api/chk'*)
./"my api"/chk x => Bash(./"my api"/chk*)
"a=b c/chk" x => Bash("a=b c/chk"*)
CI=1 "a=b c/chk" x => Bash("a=b c/chk"*),Bash(CI=1 "a=b c/chk"*)
a=1 B='x y' C=x\ y true z => Bash(true*),Bash(a=1 B='x y' C=x\ y true*)
A="x, y" true z => Bash(true*)
"say \"hi\" now" x => Bash("say \"hi\" now"*)
"my api/chk x => Bash("my*)
RULES
word_rules v11 "a check with no quoted or escaped space in its leading words keeps its rules" <<'RULES'
./mvnw -B -ntp test => Bash(./mvnw*)
SKIP_STRESS=1 bash -c true => Bash(bash*),Bash(SKIP_STRESS=1 bash*)
bash -c "a b" => Bash(bash*)
A=1 B=2 true "a b" => Bash(true*),Bash(A=1 B=2 true*)
A="x" true z => Bash(true*),Bash(A="x" true*)
"true" z => Bash("true"*)
LIST=a,b true z => Bash(true*)
A=1 => Bash(A=1*)
true "it => Bash(true*)
RULES

# (z) #1048: what a build session reaches for is granted, steered or answered with a reason
# (zg) AC-2 D-2 OR-1: an xargs segment of a check also grants the command it runs on its own, by the same cut prefix — the
#      value -n takes skipped, never a bare word, never one run by rm, a shell, env, eval, exec, sudo, nohup, cd or python3.
#      xargs -r and empty input keep every check from running anything
chk=$'- find . -name \'no-such-*.sh\' -type f -print0 | xargs -0 -r shellcheck -e SC1091,SC2015,SC2181\n- printf \'\' | xargs -0 -r -n 1 jq empty\n- printf \'\' | xargs -0 -r sudo ls\n- printf \'\' | xargs -0 -r date'
for x in rm sh bash zsh env eval exec sudo nohup cd python3; do chk="$chk"$'\n'"- printf '' | xargs -0 -r -n 1 $x -c a,b"; done
fixture zg "$chk"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(zg) checks whose xargs segments run a tool"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); miss=""
for c in 'shellcheck -e SC1091 plugins/x.sh' 'jq empty a.json'; do granted "$c" || miss="$miss [$c]"; done
for c in 'shellcheck plugins/x.sh' 'sudo ls x' 'date'; do granted "$c" && miss="$miss [granted: $c]"; done
for x in rm sh bash zsh env eval exec sudo nohup cd python3; do
  granted "$x -c a" && miss="$miss [granted: $x -c a]"; granted "xargs -0 -r -n 1 $x -c a" && miss="$miss [granted: xargs -0 -r -n 1 $x -c a]"
done
[ -z "$miss" ] && ok "(zg) AC-2: shellcheck -e and jq empty are granted on their own; a bare word, sudo, rm, a shell, env, eval, exec, nohup, cd and python3 are not, through xargs or alone" || bad "(zg) AC-2 allowlist wrong:$miss"
# (zh) AC-1 AC-3 AC-4 AC-5 AC-6 on a plain github run
fixture zh; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(zh) a plain github run"
bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1); wt=$(grep -A1 -x -- '--add-dir' "$FAKE_GH/args-1.txt" | sed -n 2p); scr=$(awk 'p { print; p = 0 } $0 == "--add-dir" { p = 1 }' "$FAKE_GH/args-1.txt" | sed -n 2p)
[[ ",$bal," == *,Grep,* && ",$bal," == *,Glob,* ]] && ! granted 'grep -n x a.sh' && ! granted 'ls -la' && ! granted 'wc -l a.sh' && ! granted 'head -n 1 a.sh' \
  && ok "(zh) AC-1: the build has the Grep and Glob tools and no Bash grep, ls, wc or head" || bad "(zh) AC-1 build allowlist: $bal"
granted 'gh pr edit 7 --body-file /x/b.md' && ! granted 'gh pr edit 7 --body x' && ! granted 'gh pr edit 7 --add-label x' \
  && ok "(zh) AC-3: gh pr edit --body-file is granted, gh pr edit otherwise is not" || bad "(zh) AC-3 gh pr edit: $bal"
grep -q "Run the checks listed below and the tests your change touches, never a verification list from the repo's CLAUDE.md or docs" "$FAKE_GH/prompt-1.txt" \
  && ok "(zh) AC-4: the build prompt runs the listed checks and the touched tests, never a CLAUDE.md or docs list" || bad "(zh) AC-4 sentence missing from the build prompt"
fetch=$(grep -o "Fetch it with exactly '[^']*'" "$FAKE_GH/prompt-1.txt" | sed "s/^Fetch it with exactly '//; s/'\$//")
[ "$fetch" = 'gh issue view 42 --json title,body,comments' ] && granted "$fetch" && ok "(zh) AC-5: the prompt's ticket fetch is '$fetch', and the build allowlist grants it" || bad "(zh) AC-5 fetch '${fetch:-none}' missing or not granted"
bset=$(grep -A1 -x -- '--settings' "$FAKE_GH/args-1.txt" | tail -n 1); rset=$(grep -A1 -x -- '--settings' "$FAKE_GH/args-2.txt" | tail -n 1)
hcmd=$(jq -r '.hooks.PermissionRequest[0].hooks[0].command // empty' <<<"$bset" 2>/dev/null)
hook_says() { # hook_says <tool> <file_path-or-command>: what the build's hook command, run as the settings write it, decides
  jq -cn --arg t "$1" --arg v "$2" '{hook_event_name:"PermissionRequest",cwd:"/",tool_name:$t,tool_input:(if $t == "Bash" then {command:$v} else {file_path:$v,content:"x"} end)}' \
    | bash -c "$hcmd" | jq -r '.hookSpecificOutput.decision | .behavior + " " + (.message // "")'
}
[ "$(sed -n "s/^bash '\([^']*\)'.*/\1/p" <<<"$hcmd")" = "$(cd "$(dirname "$RUN")/../../tools" && pwd)/lane-permission-hook.sh" ] \
  && [ "$(hook_says Write "$wt/.claude/NOTES.md")" = 'allow ' ] && [[ "$(hook_says Write "$wt/.claude/settings.json")" == deny* ]] \
  && [[ "$(hook_says Bash "wc -l $scr/log")" == 'deny wc is not granted'* ]] && [[ "$(hook_says Bash "wc -l $d/main/x")" == *'withheld from lane sessions'* ]] \
  && jq -e 'has("hooks") | not' <<<"$rset" >/dev/null 2>&1 \
  && ok "(zh) AC-6: the build's --settings runs the dev-pipeline tools hook on PermissionRequest, given its worktree and scratch dir; the review's has no hooks" \
  || bad "(zh) AC-6 build settings: $bset · review settings: $rset"
[ "$(hook_says Bash "chmod +x $wt/scripts/new-selftest.sh")" = 'allow ' ] && [[ "$(hook_says Bash "chmod +x $wt/.claude/hooks/x.sh")" == deny* ]] \
  && ok "(zh) the build's hook allows chmod +x on a worktree file and denies it in a .claude/ subdirectory" \
  || bad "(zh) build hook on chmod +x: $(hook_says Bash "chmod +x $wt/scripts/new-selftest.sh")"

# (zj) a build that makes a new script executable on disk commits 100755 and reaches the review with a clean tree;
#      the same bit set only in the index is set on disk by the scheduler, so the run goes on to the review
fixture zj; printf 'build-pr-chmod\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(zj) chmod +x on disk, then git add and commit"
[ "$(git -C "$d/origin.git" ls-tree second-shift/42 -- new-selftest.sh | cut -d' ' -f1)" = 100755 ] && [ -z "$(git -C "$d/wt/42" status --porcelain 2>/dev/null)" ] \
  && ok "(zj) the branch carries new-selftest.sh as 100755 and the worktree is clean" \
  || bad "(zj) branch entry: $(git -C "$d/origin.git" ls-tree second-shift/42 -- new-selftest.sh) · status: $(git -C "$d/wt/42" status --porcelain 2>&1 | tr '\n' '|')"
fixture zk; printf 'build-pr-update-index\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(zk) git update-index --chmod=+x alone: the scheduler sets the committed bit on disk"
grep -qF 'build: new-selftest.sh is 100755 in its commit but not executable on disk; set the bit, content unchanged' <<<"$OUT" \
  && ok "(zk) the log names the file whose exec bit the scheduler set" || bad "(zk) no exec-bit line in the log"

# (zi) #1080: a plansDir under .claude/ — the build's hook is given the record and the plan, so the build can write the plan
#      the plan coverage requires and edit the record's rows there; any other file in that dir is still denied
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":".claude/plans"}}' fixture zi
printf '.claude/*\n!.claude/plans/\n' > "$d/main/.gitignore" && git -C "$d/main" commit -qam 'track .claude/plans' && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(zi) #1080: a run whose plansDir is .claude/plans"
bset=$(grep -A1 -x -- '--settings' "$FAKE_GH/args-1.txt" 2>/dev/null | tail -n 1); wt=$(grep -A1 -x -- '--add-dir' "$FAKE_GH/args-1.txt" 2>/dev/null | sed -n 2p)
hcmd=$(jq -r '.hooks.PermissionRequest[0].hooks[0].command // empty' <<<"$bset" 2>/dev/null)
[ "$(hook_says Write "$wt/.claude/plans/main-42-plan.md")" = 'allow ' ] && [ "$(hook_says Edit "$wt/.claude/plans/main-42-decisions.md")" = 'allow ' ] \
  && [[ "$(hook_says Write "$wt/.claude/plans/notes.md")" == 'deny '*'sessions load'* ]] \
  && ok "(zi) #1080: the build's hook allows the plan and the record in .claude/plans/, and denies any other file there" \
  || bad "(zi) #1080 hook: $hcmd · plan: $(hook_says Write "$wt/.claude/plans/main-42-plan.md")"

# (w) round-eight parity: PR conventions asserted, a stopped run still leaves its block,
#     claimed-elsewhere exits 2, second run's block is its own
# E22: a lane PR stays a draft through the run, approve included — the operator marks it ready
fixture w1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(w1) [E22] a ready PR from the build"
[ "$(cut -d' ' -f2 "$FAKE_GH/ready-calls" 2>/dev/null | tr '\n' ' ')" = "undo " ] && [ -f "$FAKE_GH/draft" ] && ok "(w1) [E22] turned into a draft after the build, and still a draft after the approve" || bad "(w1) flips: $(tr '\n' '|' < "$FAKE_GH/ready-calls" 2>/dev/null)"
fixture w1d; printf 'build-pr-draft\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(w1d) [E22] a draft PR is no finding"
[ ! -s "$FAKE_GH/ready-calls" ] && ok "(w1d) [E22] a draft is never flipped, approve included" || bad "(w1d) flips: $(tr '\n' '|' < "$FAKE_GH/ready-calls" 2>/dev/null)"
fixture w1n; printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(w1n) [E22] needs-work, then the rounds are spent"
[ -f "$FAKE_GH/draft" ] && ! grep -q ' ready$' "$FAKE_GH/ready-calls" 2>/dev/null && ok "(w1n) [E22] a run that ends without an approve leaves the PR a draft" || bad "(w1n) flips: $(tr '\n' '|' < "$FAKE_GH/ready-calls" 2>/dev/null)"
fixture w1f; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; echo 'HTTP 403: Resource not accessible by integration' > "$FAKE_GH/ready-fail"; run_case "$d"; expect approved "(w1f) [E22] a flip that fails is not fatal"
grep -q 'NOT turned into a draft — HTTP 403' "$FAKE_GH/pr-body.md" && ok "(w1f) [E22] the run block names the failed flip and its reason" || bad "(w1f) run block: $(grep 'draft' "$FAKE_GH/pr-body.md" 2>/dev/null | head -2 | tr '\n' '|')"
fixture w1b; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_CLOSES=lower run_case "$d"; expect approved "(w1b) a lowercase 'closes #42' is accepted, as the old gate matched it"
fixture w2; printf 'build-pr-nobody\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"; expect checks-red-spent "(w2) a PR body without built-by/Closes is sent back, then spent"
grep -q "Closes #42" "$FAKE_GH/prompt-2.txt" && ok "(w2) the convention finding reaches the next build prompt" || bad "(w2) finding not in the next prompt"
fixture w3; printf 'build-pr\nreview-wrong-sha\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "(w3) stopped after a PR exists"
grep -q '| review-unbound |' "$FAKE_GH/pr-body.md" 2>/dev/null && ok "(w3) a stopped run still writes its run block into the PR body" || bad "(w3) no run block on a stopped run"
fixture w4; echo in-progress > "$FAKE_GH/labels"; run_case "$d"; [ "$RC" -eq 2 ] && ok "(w4) claimed-elsewhere spawned nothing and exits 2" || bad "(w4) exit $RC"
fixture w6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(w6) first run"
first_block="$(SD)/pr-body.md"; printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
( cd "$d/main" && git fetch -q origin && git reset -q --hard origin/main ) ; run_case "$d" --resume; expect approved "(w6) second run on the same ticket"
[ "$(grep -c '^| build-' "$(SD)/pr-body.md")" = 1 ] && [ "$(SD)/pr-body.md" != "$first_block" ] && ok "(w6) the second run's block lists only its own sessions" || bad "(w6) block rows: $(grep -c '^| build-' "$(SD)/pr-body.md")"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/","labels":{"queue":"ready.for.dev","claimed":"in-progress"}},"paths":{"plansDir":"docs/plans"}}' fixture w7
printf 'ready-for-dev\nopus\n' > "$FAKE_GH/labels"; run_case "$d"; expect not-queued "(w7) a queue label with regex metacharacters is matched exactly (ready-for-dev is not ready.for.dev)"

# (x) round-ten parity: TERM exits 143 and kills the session, the ready probe gates only a render,
#     a PR-only fix does not dead-end, where the jira ticket line may stand, ci red reported
session_sleep_wait() { local i; for ((i = 0; i < 240; i++)); do session_sleep_alive && return 0; sleep 0.5; done; return 1; }
fixture x1; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"
( cd "$d/main" && exec bash "$RUN" 42 > "$d/x1.log" 2>&1 ) & rp=$!
session_sleep_wait || bad "(x1) the build session never started"
kill -TERM "$rp"; wait "$rp"; xrc=$?
[ "$xrc" -eq 143 ] && ok "(x1) TERM exits 143" || bad "(x1) TERM exit $xrc"
sleep 1; if pgrep -f "$T/bin/claude" >/dev/null 2>&1 || session_sleep_alive; then bad "(x1) the session outlived the scheduler"; pkill -f "$T/bin/claude" 2>/dev/null; session_sleep_reap; else ok "(x1) the session and its children were killed with the scheduler"; fi
grep -q 'claim left in place' "$d/x1.log" && grep -qx in-progress "$FAKE_GH/labels" && ok "(x1) the claim is left in place on TERM" || bad "(x1) claim state wrong after TERM"
scr="$(sed -n 's/^.* \[run\] scratch: \(.*\) (both sessions.*$/\1/p' "$d/x1.log")"; toc="$(tar -tf "$(SD)/scratch.tar" 2>&1)"
[ -n "$scr" ] && [ ! -e "$scr" ] && grep -qx './probe-1.txt' <<<"$toc" \
  && ok "(x1) #964 D-2: on TERM the scratch dir is archived into \$STATE and removed" || bad "(x1) #964 D-2: scratch '${scr:-none}' $([ -e "$scr" ] && echo kept), archive: $(tr '\n' ' ' <<<"$toc")"
fixture x1b; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"
( cd "$d/main" && exec perl -e '$SIG{INT} = "DEFAULT"; exec @ARGV or die' -- bash "$RUN" 42 > "$d/x1b.log" 2>&1 ) & rp=$!
session_sleep_wait || bad "(x1b) the build session never started"
kill -INT "$rp"; wait "$rp"; xrc=$?
[ "$xrc" -eq 130 ] && grep -q 'interrupted; claim left in place' "$d/x1b.log" && ok "(x1b) [B18] INT exits 130" || bad "(x1b) INT exit $xrc"
sleep 1; if session_sleep_alive; then bad "(x1b) [B18] the session outlived the scheduler on INT"; session_sleep_reap; else ok "(x1b) [B18] the session was reaped on INT"; fi
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true","readyProbe":"http://127.0.0.1:9/"}}}' fixture x2 "- true" $'\n## Design\n\nDesign: none — a wording change, nothing renders\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(x2) a readyProbe gates nothing on a ticket declared Design: none"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\",\"readyProbe\":\"http://127.0.0.1:9/\"}}}" fixture x3 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(x3) a dead readyProbe stops an armed ticket before rendering"
[ "$RC" -eq 2 ] && ok "(x3) infra stop, exit 2, no attempt spent" || bad "(x3) exit $RC"
fixture x4; printf 'build-pr-nobody\nbuild-pr-fixbody\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(x4) a PR-only fix (the body) is accepted without the head moving"
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture x5
printf 'build-pr-jira-outside\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
OUT="$( cd "$d/main" && RUN_CHECKS_RED_MAX=2 bash "$RUN" GH-42 --build-model opus 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "(x5) the jira ticket line outside the Jira Items heading passes"
item4="$(grep '^4\. ' "$FAKE_GH/prompt-1.txt")"
[[ "$item4" == *"'Closes [GH-42](<browse URL>)'"*'where the template asks for the ticket'*"'### Jira Items'"* ]] && ok "(x5) the prompt asks for the line at the template's place, with the heading as the fallback" || bad "(x5) item 4: $item4"
# The PR body of a build is the lib's, with its ticket section replaced by $FAKE_GH/ticket-part, in which LINE stands for
# the bare ticket line, LINKED for the linked one that the build prompt names, with a URL filled in, and CODE for its inline-code one
cat > "$T/bin/claude-ticket-part" <<'EOF'
#!/usr/bin/env bash
"$(dirname "$0")/claude" "$@"; rc=$?
[[ "$*" == *-build-* ]] || exit "$rc"
line="$(grep -oE 'Closes \[[^]]+\]' "$FAKE_GH/prompt-1.txt" | head -n 1)"
linked="$(sed -nE "s/^4\. .*'(Closes \[([^]]+)\]\()<browse URL>\)'.*/\1https:\/\/acme.atlassian.net\/browse\/\2)/p" "$FAKE_GH/prompt-1.txt")"
code="$(grep -oE '`Closes \[[^]]+\]`' "$FAKE_GH/prompt-1.txt" | head -n 1)"
part="$(cat "$FAKE_GH/ticket-part")"; b="$FAKE_GH/pr-created-body.txt"
part="${part//LINKED/$linked}"; part="${part//CODE/$code}"
{ sed '/^### Jira Items$/,$d' "$b"; printf '%s\n' "${part//LINE/$line}"; } > "$b.tmp" && mv "$b.tmp" "$b"
exit "$rc"
EOF
chmod +x "$T/bin/claude-ticket-part"
jira_body() { # jira_body <case> <key> <ticket part> <plan>: a jira run whose build writes that ticket part
  FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z_]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture "$1"
  [ "$CASE_ON" -eq 1 ] || return 0
  printf '%s\n' "$3" > "$FAKE_GH/ticket-part"; printf '%b' "$4" > "$FAKE_CLAUDE_PLAN"; mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/$2-ledger.md"
  OUT="$( cd "$d/main" && RUN_CLAUDE="$T/bin/claude-ticket-part" RUN_CHECKS_RED_MAX=2 bash "$RUN" "$2" --build-model opus 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
}
jira_passes() { jira_body "$1" "$2" "$3" 'build-pr\nreview-approve\n'; expect approved "($1) the ticket part '${3//$'\n'/ | }' passes"; }
jira_refused() {
  jira_body "$1" GH-42 "$2" 'build-pr\nbuild-push-only\n'; expect checks-red-spent "($1) the ticket part '${2//$'\n'/ | }' is sent back"
  grep -qE "(^|- )PR body must carry 'Closes \[GH-42\]'$" "$FAKE_GH/prompt-2.txt" 2>/dev/null && ok "($1) the finding names the line" || bad "($1) findings: $(grep 'PR body must' "$FAKE_GH/prompt-2.txt" 2>/dev/null | tr '\n' '|')"
}
jira_passes x5-own GH-42 $'### Jira Items\nLINE'
jira_passes x5-other GH-42 $'### Ticket\n- LINE\n\n### Jira Items\n(nothing)'
jira_passes x5-none GH_X-42 $'Text before, LINE and closes [GH_X-7]'
jira_passes x5-code GH-42 $'### Ticket\n- CODE'
grep -qxF -- "- \`Closes [GH-42]\`" "$FAKE_GH/pr-created-body.txt" 2>/dev/null && ok "(x5-code) the body holds the inline-code line" || bad "(x5-code) body: $(tail -n 2 "$FAKE_GH/pr-created-body.txt" 2>/dev/null | tr '\n' '|')"
KEYS_RULE='Write every Jira key in the PR body or in a PR comment as a link or as inline code'
jira_body x5-linked GH-42 $'### Jira Items\nLINKED' 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n'; expect approved "(x5-linked) the linked line that the prompt names passes, in two rounds"
grep -qxF 'Closes [GH-42](https://acme.atlassian.net/browse/GH-42)' "$FAKE_GH/pr-created-body.txt" 2>/dev/null && ok "(x5-linked) the body holds the linked line" || bad "(x5-linked) body: $(tail -n 2 "$FAKE_GH/pr-created-body.txt" 2>/dev/null | tr '\n' '|')"
rule="$(grep "^The ticket line of the PR body is 'Closes \[GH-42\](<browse URL>)'" "$FAKE_GH/prompt-1.txt" 2>/dev/null)"; miss=""
for x in "'<site>/browse/GH-42'" "the ticket's own web address" 'getAccessibleAtlassianResources' 'a link to this ticket in the ticket text' 'api.atlassian.com address is not a site' 'no site address, write the line as inline code' "\`Closes [GH-42]\`" 'Never guess a host'; do
  [[ "$rule" == *"$x"* ]] || miss="$miss [$x]"
done
[ -z "$miss" ] && ok "(x5-linked) the prompt names the URL, where the site comes from, and the line for a session without one" || bad "(x5-linked) missing:$miss"
[ -n "$rule" ] && [ "$rule" = "$(grep '^The ticket line of the PR body is ' "$FAKE_GH/prompt-3.txt" 2>/dev/null)" ] && ok "(x5-linked) the second build prompt holds the same rule" || bad "(x5-linked) the rule is not in prompt-3"
for x in 1 2 3; do
  grep -qF "$KEYS_RULE, this ticket's own key" "$FAKE_GH/prompt-$x.txt" 2>/dev/null || bad "(x5-linked) prompt-$x lacks the sentence on Jira keys"
done
grep -q '^You review PR' "$FAKE_GH/prompt-2.txt" 2>/dev/null && grep -q '^## Review findings' "$FAKE_GH/prompt-3.txt" 2>/dev/null && ok "(x5-linked) both build prompts and the review prompt were read" || bad "(x5-linked) prompts 2 and 3 are not a review and a second build"
fixture x5-github; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(x5-github) a github run"
grep -q "^4\. The line 'Closes [#]42', so" "$FAKE_GH/prompt-1.txt" 2>/dev/null && [ -s "$FAKE_GH/prompt-2.txt" ] && ! grep -qE 'browse URL|Jira key' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" \
  && ok "(x5-github) its prompts hold the github line and neither jira text" || bad "(x5-github) $(grep -oE 'browse URL|Jira key|^4\. .{30}' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" 2>/dev/null | tr '\n' '|')"
jira_refused x5-missing $'### Jira Items\nGH-42\nCloses []'
jira_refused x5-longer $'### Jira Items\nCloses [GH-421]\nencloses [GH-42]'
fixture x6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; touch "$FAKE_GH/ci-red"; run_case "$d" --max-rounds 1; expect rounds-spent "(x6) an approve on a CI-red head does not end approved"
grep -q '| red |' "$FAKE_GH/pr-body.md" && ok "(x6) a red CI is reported in the run block" || bad "(x6) CI red not reported"
fixture x7; printf 'build-pr-keyed-title\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"; expect checks-red-spent "(x7) a PR title carrying the ticket key is sent back"
grep -qF 'PR title must not carry #42' "$FAKE_GH/prompt-2.txt" && ok "(x7) the next build is told the title carries #42" || bad "(x7) prompt-2 lacks the title finding"
fixture x8; printf 'build-pr-keyed-commit\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"; expect checks-red-spent "(x8) a commit message carrying the ticket key is sent back"
grep -qF 'commit messages after the record commit must not carry #42' "$FAKE_GH/prompt-2.txt" && ok "(x8) the next build is told a commit carries #42" || bad "(x8) prompt-2 lacks the commit finding"
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture x9
printf 'build-pr-keyed-title\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
OUT="$( cd "$d/main" && RUN_CHECKS_RED_MAX=2 bash "$RUN" GH-42 --build-model opus 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect checks-red-spent "(x9) a jira key in the PR title is sent back, while its Closes line under Jira Items passes"
grep -qF 'PR title must not carry GH-42' "$FAKE_GH/prompt-2.txt" && ! grep -q "must carry 'Closes \[GH-42\]'" "$FAKE_GH/prompt-2.txt" && ok "(x9) only the title is a finding" || bad "(x9) prompt-2 findings: $(grep -o 'must[^.]*' "$FAKE_GH/prompt-2.txt" | head -n 3 | tr '\n' '|')"

# (y) round-eleven parity: a provider repo's ticket declares its design state, the probe wants a 2xx/3xx,
#     a timed-out session is reaped, -h prints the whole table
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture y1
run_case "$d"; expect env-design-undeclared "(y1) on a design-provider repo a record with neither frames nor 'Design: none' is refused (#705's rule)"
[ ! -f "$FAKE_GH/calls" ] && ok "(y1) refused before any build" || bad "(y1) a build ran"
fixture y2; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"; RUN_BUILD_TIMEOUT=2 run_case "$d"; expect build-blocked "(y2) a build past its ceiling is stopped"
sleep 1; if session_sleep_alive; then bad "(y2) the timed-out session's children outlived it"; session_sleep_reap; else ok "(y2) the timed-out session and its children were reaped"; fi
grep -qx 'BASH_DEFAULT_TIMEOUT_MS=120000' "$FAKE_GH/env-1.txt" && grep -qx 'BASH_MAX_TIMEOUT_MS=120000' "$FAKE_GH/env-1.txt" && ok "(y2) [F-env] a bound under 420 s floors the BUILD's Bash timeouts at the harness's own 120 s" || bad "(y2) [F-env] BUILD spawn env: $(tr '\n' ' ' < "$FAKE_GH/env-1.txt")"
# F-env: the bounds feed bash arithmetic, so a fraction is refused before the claim — it must never abandon the round loop into close-out
for v in 600.5 1.5 .; do
  fixture "fe-$v"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_BUILD_TIMEOUT="$v" run_case "$d"; expect env-config-run "(fe1) RUN_BUILD_TIMEOUT=$v is refused"
  [ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && grep -q 'RUN_BUILD_TIMEOUT must be a positive integer, got' <<<"$OUT" && ok "(fe1) $v: exit 2, no session spawned, the variable named" || bad "(fe1) $v: rc=$RC calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"
done
fixture fe2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_BUILD_TIMEOUT=7200.0 RUN_REVIEW_TIMEOUT=0900 run_case "$d"; expect approved "(fe2) a whole-number 7200.0 and a zero-padded 0900 are read as integers"
grep -qx 'BASH_MAX_TIMEOUT_MS=6900000' "$FAKE_GH/env-1.txt" && grep -qx 'BASH_MAX_TIMEOUT_MS=600000' "$FAKE_GH/env-2.txt" && ok "(fe2) 7200.0 -> 6900 s; 0900 -> 900 s, the REVIEW's Bash timeouts 300 s inside it" || bad "(fe2) env: $(cat "$FAKE_GH/env-1.txt" "$FAKE_GH/env-2.txt" | tr '\n' ' ')"
fixture fe3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=0 RUN_BUILD_TIMEOUT=9999999 RUN_REVIEW_TIMEOUT=9999999 run_case "$d"; expect approved "(fe3) an inherited background-tasks switch and huge bounds"
grep -qx 'CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1' "$FAKE_GH/env-2.txt" && ok "(fe3) REVIEW turns background tasks off over the switch it inherits" || bad "(fe3) REVIEW env: $(tr '\n' ' ' < "$FAKE_GH/env-2.txt")"
grep -qx 'BASH_MAX_TIMEOUT_MS=2147483647' "$FAKE_GH/env-1.txt" && grep -qx 'BASH_MAX_TIMEOUT_MS=2147483647' "$FAKE_GH/env-2.txt" && ok "(fe3) both sessions' Bash timeouts are capped at the JS timer maximum" || bad "(fe3) env: $(cat "$FAKE_GH/env-1.txt" "$FAKE_GH/env-2.txt" | tr '\n' ' ')"
port=$(( 20000 + RANDOM % 20000 )); ( cd "$T" && python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 ) & hs=$!
until curl -s -o /dev/null "http://127.0.0.1:$port/" 2>/dev/null; do sleep 0.2; done
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\",\"readyProbe\":\"http://127.0.0.1:$port/missing\"}}}" fixture y3 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(y3) an HTTP 404 from the readyProbe is not ready"
grep -q 'last reading: HTTP 404' <<<"$OUT" && ok "(y3) the refusal names the reading" || bad "(y3) reading not named"
kill "$hs" 2>/dev/null; wait "$hs" 2>/dev/null
fixture y4; OUT="$( cd "$d/main" && bash "$RUN" -h 2>&1 )"; grep -q '130 / 143' <<<"$OUT" && ok "(y4) -h prints the whole exit table" || bad "(y4) -h truncated"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
