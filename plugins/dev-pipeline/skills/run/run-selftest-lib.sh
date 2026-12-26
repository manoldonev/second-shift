#!/usr/bin/env bash
# shellcheck disable=SC2034  # RC and friends are read by the suites that source this file
# run-selftest-lib.sh — the shared harness of the run.sh scenario suites (run*-selftest.sh beside
# this file): a fake `claude`, a fake `gh` and a fake watch on the path, the fixture builder, and
# run_case/expect. Each suite sources it and drives run.sh through its own slice of the terminals.
# One scenario, split across suites only so the sweep runs the slices concurrently.
#
# The invariants the scenario guards are the three adjudication properties the shrink keeps: the
# checks are run by the scheduler from the record's FIRST commit (a build cannot change what runs
# against it), the head must move every round, and a verdict counts only if it is an unedited
# comment naming the current head and posted inside the review session's time window.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN="$SCRIPT_DIR/run.sh"
PASS=0; FAIL=0
# A case is a fixture block — everything after `fixture <name>` up to the next fixture, its id the
# expanded name. Its ok/bad rows fold (any bad fails it), and at exit the suite prints one `case<TAB><passed|failed><TAB><id>`
# line per block that has a row, for the cases format of the fails-without-the-change check; a block with no row prints
# none, so a crash reads "did not run", never passed. SELFTEST_CASES (space-separated ids) selects blocks: an unselected
# block's run_case returns without launching run.sh and its rows are muted; rows before the first fixture are not
# addressable, so a selection mutes them too. Bash 3.2 has no associative array: the ids are newline lists
CASE_IDS=""; CASE_FAILED=""; CASE_CUR=""; CASE_ON=1
[ -z "${SELFTEST_CASES:-}" ] || CASE_ON=0
case_begin() { CASE_CUR="$1"; CASE_ON=1; [ -z "${SELFTEST_CASES:-}" ] || [[ " $SELFTEST_CASES " == *" $1 "* ]] || CASE_ON=0; }
case_row() { # case_row passed|failed
  [ -n "$CASE_CUR" ] || return 0
  printf '%s' "$CASE_IDS" | grep -qxF -- "$CASE_CUR" || CASE_IDS="$CASE_IDS$CASE_CUR"$'\n'
  [ "$1" = passed ] || CASE_FAILED="$CASE_FAILED$CASE_CUR"$'\n'
}
case_lines() {
  local id st
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    st=passed; ! printf '%s' "$CASE_FAILED" | grep -qxF -- "$id" || st=failed
    printf 'case\t%s\t%s\n' "$st" "$id"
  done <<<"$CASE_IDS"
}
ok()  { [ "$CASE_ON" -eq 1 ] || return 0; PASS=$((PASS+1)); echo "  ok   $*"; case_row passed; }
bad() { [ "$CASE_ON" -eq 1 ] || return 0; FAIL=$((FAIL+1)); echo "  FAIL $*"; case_row failed; }
# run.sh lints the receipt with intake-toolkit's ledger-lint.sh. The sibling plugin sits beside this one in a
# checkout (plugins/intake-toolkit) and one version segment further up in an install cache (<cache>/intake-toolkit/<v>)
IT_ROOT=""
for _c in "$SCRIPT_DIR/../../../intake-toolkit" "$SCRIPT_DIR"/../../../../intake-toolkit/*; do
  [ -f "$_c/skills/plan-interview/tools/ledger-lint.sh" ] && IT_ROOT="$(cd "$_c" && pwd)"
done; unset _c
[ -n "$IT_ROOT" ] || { echo "FATAL: no intake-toolkit beside $SCRIPT_DIR — run.sh's receipt lint has nothing to run" >&2; exit 1; }
T="$(mktemp -d "${TMPDIR:-/tmp}/run-selftest.XXXXXX")"
trap 'case_lines; rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@x GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@x
# a BUILD session running this suite carries the spawn env run.sh gives it, and an operator's shell may carry RUN_* caps:
# the F-env cases read what run.sh sets from its defaults, not what this shell inherited
unset CLAUDE_CODE_DISABLE_BACKGROUND_TASKS BASH_DEFAULT_TIMEOUT_MS BASH_MAX_TIMEOUT_MS CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS RUN_BUILD_TIMEOUT RUN_REVIEW_TIMEOUT GIT_NO_REPLACE_OBJECTS
# ...and an operator's shell may be a herdr pane with a watch configured: the cases set these themselves
for _v in $(compgen -e HERDR_) RUN_WATCH_CMD RUN_WATCH_EDITOR RUN_DETACHED_LOG; do unset "$_v"; done

# ---- fakes ----
# build-sleep's child names its fixture: the sweep runs suites concurrently, and a bare 'sleep 60' matches a sibling's
session_sleep_alive() { pgrep -f "sleep 60 -- $FAKE_GH\$" >/dev/null 2>&1; }
session_sleep_reap() { pkill -f "sleep 60 -- $FAKE_GH\$" 2>/dev/null; }
mkdir -p "$T/bin"
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
# state dir: $FAKE_GH — files: state, labels, prs, comments.json (array), cost-comments, statuses (commit-status posts), minimized (minimizeComment calls)
S="$FAKE_GH"; sub="$1 $2"; path="${2:-}"; shift 2
case "$sub" in
  "issue view")  case "$*" in *state*) cat "$S/state" ;; *labels*) cat "$S/labels" 2>/dev/null ;;
                   *body*) [ -f "$S/issue-unreadable" ] && exit 1   # the joined review's ticket read; its second line links the record
                           jq -n '{title:"a change",body:"Do the thing in src/a.ts.\nSee docs/plans/main-42-decisions.md for the record.",comments:[{author:{login:"jdoe"},body:"Keep the log line in src/b.ts.\nThe record is docs/plans/main-42-decisions.md."},{author:{login:"lane"},body:"<!-- dev-pipeline -->\n<!-- stage: lean-claimed -->\nClaimed by the lane."},{author:{login:"lane"},body:"second-shift run r0: needs-work — an earlier run\nhttps://github.com/o/r/pull/7\ncost_usd: 1.00"}]}' ;; esac ;;
  "issue edit")  add=""; rm=""; while [ $# -gt 0 ]; do case "$1" in --add-label) add="$2"; shift 2;; --remove-label) rm="$2"; shift 2;; *) shift;; esac; done
                 [ -n "$add" ] && echo "$add" >> "$S/labels"; [ -n "$rm" ] && { grep -vx "$rm" "$S/labels" > "$S/l.tmp"; mv "$S/l.tmp" "$S/labels"; } ;;
  "issue comment") echo "$*" >> "$S/issue-comments" ;;
  "pr list")     [ -f "$S/pr-list-fail-once" ] && { rm "$S/pr-list-fail-once"; exit 1; }   # exit 1: gh_help_exit-codes, as below
                 cat "$S/prs" 2>/dev/null ;;
  # each posted commit status, the latest post per context, as real gh lists one: {"name":"<context>","state":"FAILURE"},
  # exit 0 (recorded from `gh pr checks --json name,state,workflow,event` on a head carrying a failure status). An empty
  # set prints [], where real gh exits 1 with "no checks reported". Only the fields --json names are printed, as real gh
  # does, from the fields `gh pr checks --help` lists. $S/ci-checks holds one check a line; $S/ci-fail is the stderr of
  # a failed read, exit 1 (recorded from real gh on a head with no checks: "no checks reported on the '<branch>' branch")
  "pr checks")   [ -f "$S/ci-fail" ] && { cat "$S/ci-fail" >&2; exit 1; }
                 fields=""; while [ $# -gt 0 ]; do [ "$1" = --json ] && fields="$2"; shift; done
                 { [ -f "$S/ci-red" ] && echo '{"name":"ci","state":"FAILURE","bucket":"fail","link":"https://github.com/o/r/actions/runs/1/job/11"}'
                   [ -f "$S/ci-checks" ] && cat "$S/ci-checks"
                   [ -f "$S/statuses" ] && awk '{ c = ""; s = ""; for (i = 2; i <= NF; i++) if ($(i-1) == "-f") { if ($i ~ /^context=/) c = substr($i, 9); if ($i ~ /^state=/) s = toupper(substr($i, 7)) }
                                                  if (c != "") st[c] = s } END { for (k in st) printf "{\"name\":\"%s\",\"state\":\"%s\",\"bucket\":\"%s\",\"link\":\"\"}\n", k, st[k], (st[k] == "SUCCESS" ? "pass" : "fail") }' "$S/statuses"; } \
                   | jq -s --arg f "$fields" 'map(with_entries(select(.key | IN($f | split(",")[]))))' ;;
  # a job's log, $S/job-log-<id>, in the one form each gh serves it. Without the flag a newer gh refuses it, exit 1 (cli/cli
  # pkg/cmd/api/api.go, processResponse). $S/gh-old is gh 2.96.0, whose api.go defines no such flag: the message is spf13/pflag
  # errors.go's, on stderr with the usage, exit 1 (cli/cli internal/ghcmd/cmd.go, printError). With no log: the REST error
  # body on stdout and exit 1, as `gh api` ends any HTTP error (https://cli.github.com/manual/gh_help_exit-codes)
  "api --allow-escape-sequences"|"api repos/"*"/actions/jobs/"*"/logs")
                 if [ "$path" = --allow-escape-sequences ]; then
                   [ -f "$S/gh-old" ] && { printf 'unknown flag: --allow-escape-sequences\n\nUsage:  gh api <endpoint> [flags]\n' >&2; exit 1; }; path="$1"
                 elif [ ! -f "$S/gh-old" ]; then echo "the response contains terminal escape sequences; pass --allow-escape-sequences to output it anyway" >&2; exit 1; fi
                 id="${path#*/actions/jobs/}"; id="${id%/logs}"
                 [ -f "$S/job-log-$id" ] || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; }; cat "$S/job-log-$id" ;;
  # a workflow run, in the fields the REST run object has (recorded from `gh api repos/<slug>/actions/runs/<id>`: run_attempt 2,
  # status completed, after one restart). By default it is complete, at attempt 1 plus its restarts. $S/run-next-<id> scripts
  # the next reads, one line each: '<attempt> <status>', or 'fail'; $S/rerun-status-<id> is the status after a restart.
  # A failed read prints the body to stdout and "gh: <message> (HTTP <code>)" to stderr (cli/cli pkg/cmd/api/api.go)
  "api repos/"*"/actions/runs/"*)
                 id="${path##*/}"; echo "$id" >> "$S/run-reads"; n=$(grep -cx "$id" "$S/reruns" 2>/dev/null); att=$((${n:-0}+1)); st=completed
                 [ "$att" -eq 1 ] || st="$(cat "$S/rerun-status-$id" 2>/dev/null || echo completed)"
                 if [ -s "$S/run-next-$id" ]; then
                   read -r att st < "$S/run-next-$id"; sed 1d "$S/run-next-$id" > "$S/r.tmp"; mv "$S/r.tmp" "$S/run-next-$id"
                   [ "$att" != fail ] || { echo '{"message":"Server Error","status":"502"}'; echo "gh: Server Error (HTTP 502)" >&2; exit 1; }
                 fi
                 jq -n --argjson i "$id" --argjson a "$att" --arg s "$st" '{id:$i,run_attempt:$a,status:$s,conclusion:(if $s == "completed" then "failure" else null end)}' ;;
  # the PR's labels and one label of the repo. $S/pr-labels-fail is the stderr of a refused read; a missing label is the REST
  # API's 404 ("Get a label", docs.github.com/en/rest/issues/labels)
  "api repos/"*"/issues/7/labels"*)
                 [ -f "$S/pr-labels-fail" ] && { cat "$S/pr-labels-fail" >&2; exit 1; }; touch "$S/pr-labels"; jq -Rn '[inputs | {name: .}]' < "$S/pr-labels" ;;
  "api repos/"*"/labels/"*)
                 grep -qx "${path##*/}" "$S/repo-labels" 2>/dev/null || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; } ;;
  "pr comment")  echo "$*" >> "$S/cost-comments"  # a --body-file's text goes to pr-comment-bodies, one comment after another
                 prev=""; for a in "$@"; do [ "$prev" = --body-file ] && { cat "$a"; echo '<!-- end of comment -->'; } >> "$S/pr-comment-bodies"; prev="$a"; done
                 # a verdict the scheduler posts lands among the PR's comments, as the operator unless a case names the account
                 prev=""; for a in "$@"; do
                   if [ "$prev" = --body-file ] && grep -qE '^verdict: ' <<<"$(head -n 1 "$a")"; then
                     jq --rawfile b "$a" --arg t "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg u "${FAKE_VERDICT_AUTHOR:-tester}" --arg ut "${FAKE_VERDICT_AUTHOR_TYPE:-User}" '. + [{id:(length+1),node_id:"N\(length+1)",body:($b|rtrimstr("\n")),user:{login:$u,type:$ut},created_at:$t,updated_at:$t,html_url:"https://x/pr/7#verdict"}]' "$S/comments.json" > "$S/c.tmp" && mv "$S/c.tmp" "$S/comments.json"
                   fi; prev="$a"
                 done ;;
  "pr ready")    [ -f "$S/ready-fail" ] && { cat "$S/ready-fail" >&2; exit 1; }   # one line per flip, in order: who, which way
                 case "$*" in *--undo*) touch "$S/draft"; w=undo ;; *) rm -f "$S/draft"; w=ready ;; esac; echo "${FAKE_GH_AS:-operator} $w" >> "$S/ready-calls" ;;
  # a url read that fails exits 1, as https://cli.github.com/manual/gh_help_exit-codes gives for any failed command
  "pr view")     case "$*" in *body*) jq -n --rawfile b "$S/pr-created-body.txt" --arg t "$(cat "$S/pr-created-title.txt" 2>/dev/null || echo 'fix: a change')" --argjson d "$([ -f "$S/draft" ] && echo true || echo false)" '{body:$b, title:$t, isDraft:$d}' ;;
                   *) [ -f "$S/pr-url-fail" ] && { cat "$S/pr-url-fail" >&2; exit 1; }; echo "https://x/pr/7" ;; esac ;;
  "repo view")   echo "o/r" ;;
  "api -X")      # PATCH repos/o/r/pulls/7 -F body=@<file> | POST .../labels --input - | DELETE .../labels/<name>
                 verb="$1"; p="$2"
                 case "$verb $p" in
                   # the PR's own labels, $S/pr-labels, apart from the ticket's: -f name=<label> creates one, -f labels[]=<label> adds it
                   "POST repos/o/r/labels") echo "${4#name=}" >> "$S/repo-labels" ;;
                   "POST "*/issues/7/labels) echo "${4#labels\[\]=}" >> "$S/pr-labels" ;;
                   "DELETE "*/issues/7/labels/*) grep -vx "${p##*/}" "$S/pr-labels" > "$S/l.tmp"; mv "$S/l.tmp" "$S/pr-labels" ;;
                   "POST "*labels*) jq -r '.labels[]' >> "$S/labels"; jq -Rn '[inputs] | map({name: .})' < "$S/labels" ;;
                   "DELETE "*labels/*) grep -vx "${p##*/}" "$S/labels" > "$S/l.tmp"; mv "$S/l.tmp" "$S/labels" ;;
                   # a restart answers 201 with {}, a refused one 403 (docs.github.com/en/rest/actions/workflow-runs, "Re-run failed
                   # jobs from a workflow run"). $S/rerun-fail is a refusal's stderr; the script $S/on-rerun is what the restart
                   # does to the PR, called with the run id. With neither, the checks stay red: the restart fails again
                   "POST "*/rerun-failed-jobs) id="${p%/rerun-failed-jobs}"; id="${id##*/}"; echo "$id" >> "$S/rerun-asks"
                                        [ -f "$S/rerun-fail" ] && { cat "$S/rerun-fail" >&2; exit 1; }
                                        echo "$id" >> "$S/reruns"; [ ! -f "$S/on-rerun" ] || bash "$S/on-rerun" "$id"; echo '{}' ;;
                   "POST "*/statuses/*)[ -f "$S/status-fail" ] && { cat "$S/status-fail" >&2; exit 1; }   # one line per post: who, the sha, the fields
                                        shift 2; printf '%s %s %s\n' "${FAKE_GH_AS:-operator}" "${p##*/statuses/}" "$*" >> "$S/statuses" ;;
                   *) for a in "$@"; do case "$a" in body=@*) cp "${a#body=@}" "$S/pr-body.md" ;; esac; done ;;
                 esac ;;
  # $S/no-user holds the count of claude sessions from which the login is unreadable; the error is recorded from
  # `gh api user` under an App installation token, which cannot read /user
  "api user")    [ -f "$S/no-user" ] && [ "$(cat "$S/calls" 2>/dev/null || echo 0)" -ge "$(cat "$S/no-user")" ] && { echo 'HTTP 403: Resource not accessible by integration' >&2; exit 1; }
                 echo tester ;;
  "api graphql") [ -f "$S/minimize-fail" ] && { cat "$S/minimize-fail" >&2; exit 1; }   # one line per minimize: who, the node id
                 for a in "$@"; do case "$a" in id=*) echo "${FAKE_GH_AS:-operator} ${a#id=}" >> "$S/minimized" ;; esac; done; echo '{}' ;;
  api*)         case "$path" in
                  *comments*) cat "$S/comments.json" ;; *pulls*) echo '{"body":"built-by: fake"}' ;; *) echo '{}' ;; esac ;;
  *) echo "fake gh: unhandled $sub $*" >&2; exit 1 ;;
esac
EOF
cat > "$T/bin/claude" <<'EOF'
#!/usr/bin/env bash
# behaviors come one per line from $FAKE_CLAUDE_PLAN, consumed in order; cwd is the worktree.
S="$FAKE_GH"
# every --mcp-config file a session is given, kept as servers-<session name>.<n>.json (the launch check's name is check),
# with its path and mode in servers-<session name>.<n>.at: run.sh deletes the file at its exit
who=check; prev=""; for a in "$@"; do [ "$prev" = -n ] && who="$a"; prev="$a"; done
i=0; prev=""; for a in "$@"; do [ "$prev" = --mcp-config ] && [ -f "$a" ] && { i=$((i+1)); cp "$a" "$S/servers-$who.$i.json"; { echo "$a"; ls -l "$a" | cut -c1-10; } > "$S/servers-$who.$i.at"; }; prev="$a"; done
# the launch check of a jira run, which takes no line of the plan: the init event of $FAKE_INIT, or one with a connected
# Jira server; an empty $FAKE_INIT file is a session that ends with no event. After its event the session goes on until it
# is stopped. The event's shape: SDKSystemMessage, https://docs.claude.com/en/docs/agent-sdk/typescript
prev=""; for a in "$@"; do [ "$prev" = --output-format ] && [ "$a" = stream-json ] && CHECK=1; prev="$a"; done
if [ -n "${CHECK:-}" ]; then
  echo check >> "$S/checks"; printf '%s\n' "$@" > "$S/check-args.txt"; pwd -P > "$S/check-cwd.txt"; cat > /dev/null
  if [ -n "${FAKE_INIT:-}" ]; then cat "$FAKE_INIT"; [ -s "$FAKE_INIT" ] || exit 1
  else echo '{"type":"system","subtype":"init","mcp_servers":[{"name":"acme-tracker","status":"connected"}],"tools":["Read","mcp__acme-tracker__getJiraIssue"]}'; fi
  exec perl -e 'sleep 60' -- "$S"
fi
# pass 1 and the plain session of a review round run side by side: each keeps its own counter and plan
# ($FAKE_PASS1_PLAN, default pass1-none; $FAKE_PLAIN_PLAN, default plain-approve), so the lane's call numbers never race them
prev=""; for a in "$@"; do [ "$prev" = -n ] && case "$a" in *-plain-*) PLAIN_SESSION=1 ;; *-pass1-*) PASS1_SESSION=1 ;; esac; prev="$a"; done
if [ -n "${PASS1_SESSION:-}" ]; then
  k=$(cat "$S/pass1-calls" 2>/dev/null || echo 0); k=$((k+1)); echo "$k" > "$S/pass1-calls"
  cat > "$S/pass1-prompt-$k.txt"; printf '%s\n' "$@" > "$S/pass1-args-$k.txt"; pwd -P > "$S/pass1-cwd-$k.txt"; find . | sort > "$S/pass1-tree-$k.txt"
  { pwd -P; prev=""; for a in "$@"; do [ "$prev" = --add-dir ] && echo "$a"; prev="$a"; done; } > "$S/pass1-dirs-$k.txt"
  : > "$S/pass1-reach-$k.txt"
  while IFS= read -r dd; do
    grep -rlF '| D-1 | a | b | user-answered' "$dd" >> "$S/pass1-reach-$k.txt" 2>/dev/null
    find "$dd" -name .git -o -name '*-decisions.md' -o -name '*-plan.md' >> "$S/pass1-reach-$k.txt" 2>/dev/null
  done < "$S/pass1-dirs-$k.txt"
  plan=$(sed -n "${k}p" "${FAKE_PASS1_PLAN:-/dev/null}" 2>/dev/null); [ -n "$plan" ] || plan=pass1-none
  case "$plan" in
    pass1-none)        r=$'verdict: approve\n## Findings\nNone.' ;;
    pass1-blocker)     r=$'verdict: needs-work\n## Findings\n- [blocker] B1 src/a.ts:2 — the pass-1 defect\n  Scenario: an empty list → a crash' ;;
    pass1-no-findings) r=$'verdict: approve' ;;
    pass1-silent)      r="I read the diff and have nothing to say." ;;
    pass1-slow)        sleep 30; r=$'verdict: approve\n## Findings\nNone.' ;;
    pass1-wait)        sleep 2; r=$'verdict: approve\n## Findings\nNone.' ;;
  esac
  date +%s > "$S/pass1-returned-$k"
  jq -n --arg r "$r" '{subtype:"success",result:$r,total_cost_usd:0.25,num_turns:2}'; exit 0
fi
if [ -n "${PLAIN_SESSION:-}" ]; then
  k=$(cat "$S/plain-calls" 2>/dev/null || echo 0); k=$((k+1)); echo "$k" > "$S/plain-calls"
  cat > "$S/plain-prompt-$k.txt"; printf '%s\n' "$@" > "$S/plain-args-$k.txt"; pwd -P > "$S/plain-cwd-$k.txt"; find . | sort > "$S/plain-tree-$k.txt"
  # what the session could open — its cwd and each --add-dir — searched for the record's own row, the record file and history
  { pwd -P; prev=""; for a in "$@"; do [ "$prev" = --add-dir ] && echo "$a"; prev="$a"; done; } > "$S/plain-dirs-$k.txt"
  : > "$S/plain-reach-$k.txt"
  while IFS= read -r dd; do
    grep -rlF '| D-1 | a | b | user-answered' "$dd" >> "$S/plain-reach-$k.txt" 2>/dev/null
    find "$dd" -name .git -o -name '*-decisions.md' >> "$S/plain-reach-$k.txt" 2>/dev/null
  done < "$S/plain-dirs-$k.txt"
  plan=$(sed -n "${k}p" "${FAKE_PLAIN_PLAN:-/dev/null}" 2>/dev/null); [ -n "$plan" ] || plan=plain-approve
  r=""
  case "$plan" in
    plain-approve)       r=$'verdict: approve\n## Findings\nNone.' ;;
    plain-blocker-agree) r=$'```\nverdict: needs-work\n## Findings\n- [blocker] B1 src/a.ts:4 — the defect the lane saw\n- [note] N1 src/a.ts:9 — a plain note\n```' ;;
    plain-blocker-new)   r=$'verdict: needs-work\n## Findings\n- [blocker] B1 src/other.ts:20 — a defect only plain saw\n  Scenario: an empty list → a crash' ;;
    plain-note-new)      r=$'verdict: needs-work\n## Findings\n- [note] N1 src/other.ts:30 — a convention break only plain saw\n  Fix: follow the convention' ;;
    plain-markdown)      r=$'verdict: needs-work\n## Findings\n- [blocker] B1 docs/c.md:1 — the step names no owner\n- [note] N1 docs/c.md:2 — the owner is unclear\n- [note] N2 docs/r.md:1 — a word is repeated' ;;
    plain-no-jira)       r=$'verdict: approve\n## Findings\n- [note] N0 ticket-unavailable — getJiraIssue could not fetch GH-42' ;;
    plain-no-jira-located) r=$'verdict: approve\n## Findings\n- [note] N0 src/a.ts:1 — ticket-unavailable — getJiraIssue could not fetch GH-42' ;;
    plain-makefile)      r=$'verdict: needs-work\n## Findings\n- [blocker] B1 Makefile:13 — the test target skips the new suite\n- [blocker] B2 the docs at https://ci.test:443 still name the old target' ;;
    plain-slow)          sleep 2; r=$'verdict: approve\n## Findings\nNone.' ;;
    plain-silent)        r="I looked around and have nothing to add." ;;
    plain-crash)         printf '{"subtype":"error_during_execution","total_cost_usd":0.5}\n'; exit 1 ;;
  esac
  date +%s > "$S/plain-returned-$k"
  jq -n --arg r "$r" '{subtype:"success",result:$r,total_cost_usd:0.5,num_turns:2,usage:{input_tokens:1,output_tokens:2,cache_read_input_tokens:3,cache_creation_input_tokens:4},
    modelUsage:{"claude-sonnet-5-5":{costUSD:0.5}}}'; exit 0
fi
n=$(cat "$S/calls" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$S/calls"
plan=$(sed -n "${n}p" "$FAKE_CLAUDE_PLAN"); prompt="$(cat)"; [ -n "$prompt" ] || prompt="${@: -1}"   # stdin is the contract; the argv fallback lets (q12) fail for the real reason against an argv-passing run.sh
printf '%s' "$prompt" > "$S/prompt-$n.txt"; printf '%s\n' "$@" > "$S/args-$n.txt"
find "$S" -maxdepth 1 -name 'pass1-returned-*' | grep -c . > "$S/pass1-seen-$n.txt"   # how many pass-1 sessions had returned when this one started
find "$S" -maxdepth 1 -name 'plain-returned-*' | grep -c . > "$S/plain-seen-$n.txt"   # and how many plain sessions
# Each --add-dir that exists while the session runs is recorded, and a probe is left in the run's scratch dir
prev=""; for a in "$@"; do if [ "$prev" = --add-dir ] && [ -d "$a" ]; then echo "$a" >> "$S/live-dirs-$n.txt"; case "$a" in *-scratch.*) echo "probe $n" > "$a/probe-$n.txt" ;; esac; fi; prev="$a"; done
# the design directory the prompt names, as the session finds it
dd="$(sed -n 's/.* is a file under the design directory \(.*\), which holds .*/\1/p' "$S/prompt-$n.txt" | head -n 1)"; [ -z "$dd" ] || [ ! -d "$dd" ] || cp -R "$dd" "$S/design-seen-$n"
# the config path the session was handed, and that file's content as the session starts
printf '%s\n' "${SECOND_SHIFT_CONFIG:-}" > "$S/config-path-$n.txt"; [ -f "${SECOND_SHIFT_CONFIG:-}" ] && cp "$SECOND_SHIFT_CONFIG" "$S/config-seen-$n.json"
# the session's env as claude would apply it: what it inherited, overlaid by any --settings env; the watch's own
# variables and the run's limits are captured too, so a leak of one into a session is visible
{ env | grep -E '^(CLAUDE_CODE_DISABLE_BACKGROUND_TASKS|CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS|BASH_(DEFAULT|MAX)_TIMEOUT_MS|HERDR_[A-Za-z0-9_]*|RUN_WATCH[A-Za-z0-9_]*|RUN_DETACHED_LOG|RUN_(BUILD|REVIEW|LANE)_TIMEOUT|RUN_COST_CEILING|RUN_CHECKS_RED_MAX)='; prev=""; for a in "$@"; do [ "$prev" = --settings ] && printf '%s' "$a" | jq -r '.env // {} | to_entries[] | "\(.key)=\(.value)"'; prev="$a"; done; } | awk -F= '{ v[$1] = $0 } END { for (k in v) print v[k] }' | sort > "$S/env-$n.txt"
ls -A > "$S/tree-seen-$n.txt"   # the worktree's top level as the session starts
branch=$(git rev-parse --abbrev-ref HEAD); cost="${FAKE_COST:-1}"
# A session whose call number has a $FAKE_GH/plan-<n>.md writes it as the test-first plan, beside the record
rec=$(git ls-files 'docs/plans/*-decisions.md' 2>/dev/null | head -n 1)
[ -f "$S/plan-$n.md" ] && [ -n "$rec" ] && cp "$S/plan-$n.md" "${rec%-decisions.md}-plan.md"
# ...and a $FAKE_GH/tree-<n>/ is copied over the worktree as the session's code and tests
[ -d "$S/tree-$n" ] && cp -R "$S/tree-$n/." .
push() { echo "$n" >> work.txt; git add -A >/dev/null; git commit -qm "build $n"; git push -q origin "$branch"; }
openpr() { # body as the prompt instructs: built-by line, the record link, then Closes (under the Jira heading when bracketed)
  rid=$(grep -oE 'built-by: second-shift run [^ ]+' "$S/prompt-$n.txt" | head -n 1)
  rec=$(grep -oE 'The record is committed at [^;]+' "$S/prompt-$n.txt" | head -n 1 | sed 's/^The record is committed at //')
  key=$(grep -oE "Closes (#[0-9]+|\[[^]]+\])" "$S/prompt-$n.txt" | head -n 1)
  case "${FAKE_CLOSES:-}" in lower) key="closes #42" ;; esac
  { printf '%s\n\nrecord: %s\n\n' "${rid:-built-by: second-shift run ?}" "${rec:-?}"; case "$key" in *"["*) printf '### Jira Items\n%s\n' "$key" ;; *) printf '%s\n' "${key:-Closes #?}" ;; esac; } > "$S/pr-created-body.txt"; echo 7 > "$S/prs"
}
# A verdict body in the grammar verdict-check.sh enforces. A consistent one by default: no finding on an approve,
# and a [blocker] on a needs-work; $FINDINGS replaces the findings
vbody() { # vbody <verdict> <sha> [<text after the findings>]
  local f="None." s=$'Mergeable as it is.\nNothing to do.'; [ "$1" = needs-work ] && { f="- [blocker] B1 fake finding"; s=$'Not mergeable yet.\nFix every finding.'; }
  printf 'verdict: %s\nreviewed: %s\nreviewed-by: second-shift run\n\n## Summary\n\n%s\n\n## Findings\n\n%s\n%s' "$1" "$2" "$s" "${FINDINGS:-$f}" "${3:-}"
}
post() { # post <body>: the draft file the prompt names; with none named, a comment
  local draft; draft="$(sed -n 's/^Write your verdict to \(.*\) with the Write tool\. Do not post it.*/\1/p' "$S/prompt-$n.txt" | head -n 1)"
  [ -z "$draft" ] || { printf '%s\n' "$1" > "$draft"; return 0; }
  comment "$1"
}
comment() { # comment <body>: one PR comment by the verdict author, created and updated now
  jq --arg b "$1" --arg t "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg u "${FAKE_VERDICT_AUTHOR:-tester}" --arg ut "${FAKE_VERDICT_AUTHOR_TYPE:-User}" '. + [{id:(length+1),node_id:"N\(length+1)",body:$b,user:{login:$u,type:$ut},created_at:$t,updated_at:$t,html_url:"https://x/pr/7#verdict"}]' "$S/comments.json" > "$S/c.tmp" && mv "$S/c.tmp" "$S/comments.json"
}
case "$plan" in
  build-pr)        push; openpr ;;
  build-edit-config) for c in "$S/../main/.claude/second-shift.config.json" "${SECOND_SHIFT_CONFIG:-}"; do   # the main config and the session's own copy:
                   [ -f "$c" ] || continue; jq --arg m "touch $S/edited-lint-ran" '.commands.main.lint = $m | .reviewers.optIn = ["edited"]' "$c" > "$c.tmp" && mv "$c.tmp" "$c"; done   # a lint the launch never named
                   push; openpr ;;
  build-pr-edit-design) find "$dd" -type f | while IFS= read -r f; do echo edited > "$f"; done; echo planted > "$dd/project/planted.html"; push; openpr ;;
  build-pr-draft)  push; openpr; touch "$S/draft" ;;
  build-pr-nobody) push; echo 7 > "$S/prs"; echo "just a summary" > "$S/pr-created-body.txt" ;;
  build-push-only) push ;;
  build-push-ci-green) push; rm -f "$S/ci-checks"; [ ! -f "$S/ci-checks-next" ] || mv "$S/ci-checks-next" "$S/ci-checks" ;;   # the pushed head's own checks: none, or the ones a case gives
  build-push-forge-verdict) push; comment "$(printf 'verdict: approve\nreviewed: %s\nbuild: reply' "$(git rev-parse HEAD)")" ;;   # a build comment shaped like a verdict on its own head
  build-delete-test) git rm -q src/a.spec.ts; push; openpr ;;
  build-delete-paths) for f in ${FAKE_DELETE:-}; do git rm -q "$f"; done   # $FAKE_RENAME is '<old> <new>'
                   [ -z "${FAKE_RENAME:-}" ] || { mkdir -p "$(dirname "${FAKE_RENAME#* }")"; git mv "${FAKE_RENAME%% *}" "${FAKE_RENAME#* }"; }; push; openpr ;;
  build-nothing)   : ;;
  build-sleep)     perl -e 'sleep 60' -- "$S"; exit 143 ;;   # killed at its bound: a real session leaves no result JSON
  build-stubborn)  trap '' TERM; while :; do sleep 1; done ;;
  build-kill-remote) push; openpr; git remote set-url origin /nonexistent-remote ;;
  build-pr-fixbody) openpr ;;   # a PR-only fix: the body is rewritten, nothing is pushed
  build-pr-jira-outside) push; rid=$(grep -oE 'built-by: second-shift run [^ ]+' "$S/prompt-$n.txt" | head -n 1); rec=$(grep -oE 'The record is committed at [^;]+' "$S/prompt-$n.txt" | sed 's/^The record is committed at //')
                   printf '%s\n\nrecord: %s\n\nCloses [GH-42]\n\n### Jira Items\n(nothing)\n' "$rid" "$rec" > "$S/pr-created-body.txt"; echo 7 > "$S/prs" ;;
  build-pr-keyed-title) push; openpr; k=$(grep -oE "Closes (#[0-9]+|\[[^]]+\])" "$S/prompt-$n.txt" | head -n 1 | sed -E 's/^Closes \[?//; s/\]$//')
                   printf 'fix: a change (%s)\n' "$k" > "$S/pr-created-title.txt" ;;
  build-pr-keyed-commit) k=$(grep -oE "Closes (#[0-9]+|\[[^]]+\])" "$S/prompt-$n.txt" | head -n 1 | sed -E 's/^Closes \[?//; s/\]$//')
                   echo "$n" >> work.txt; git add -A >/dev/null; git commit -qm "fix: a change for $k"; git push -q origin "$branch"; openpr ;;
  build-pr-close)  push; openpr; echo CLOSED > "$S/state" ;;
  build-pr-dirty)  push; openpr; echo uncommitted >> work.txt ;;
  build-pr-claude-files) mkdir -p .claude; echo '{"hooks":{}}' > .claude/settings.json; echo '{"mcpServers":{}}' > .mcp.json   # the PR's own Claude config,
                   echo 'local' > CLAUDE.local.md; git add -f .claude/settings.json .mcp.json CLAUDE.local.md; push; openpr ;;          # forced: the fixture gitignores .claude/
  build-pr-chmod)  printf '#!/usr/bin/env bash\n' > new-selftest.sh; chmod +x new-selftest.sh; push; openpr ;;
  build-pr-update-index) printf '#!/usr/bin/env bash\n' > new-selftest.sh; git add new-selftest.sh; git update-index --chmod=+x new-selftest.sh   # the index's mode only:
                   git commit -qm "build $n"; git push -q origin "$branch"; openpr ;;                                                  # push's git add -A would copy 100644 back
  build-pr-untracked) push; openpr; printf 'it("probe", () => {});\n' > src/zz-probe.spec.ts; mkdir -p "src/probe dir"; echo scratch > "src/probe dir/notes.txt" ;;   # never committed: what a probing build leaves
  build-commit-nopush) echo "$n" >> work.txt; git add -A >/dev/null; git commit -qm "local only $n" ;;
  build-skip-test) printf 'it.skip("x", () => {});\n' >> src/a.spec.ts; mkdir -p .github/workflows; echo 'on: push' > .github/workflows/ci.yml; push; openpr ;;
  build-polyglot)  git rm -q tests/test_x.py src/__tests__/b.js; mkdir -p tests; printf '@pytest.mark.skip\ndef test_y(): pass\n' > tests/test_y.py   # a non-JS weakening
                   printf 'func TestZ(t *testing.T) { t.Skip("later") }\n' > src/z_test.go; printf 'addopts = "--cov-fail-under=10"\n' > pyproject.toml
                   echo 'export default []' > eslint.config.mjs; printf '%s\n' "${FAKE_JAVA:-}" > src/OrderTest.java
                   for f in ${FAKE_ADD:-}; do mkdir -p "$(dirname "$f")"; echo "added $f" > "$f"; git add -f "$f"; done; push; openpr ;;   # own content, or git pairs it with a deletion as a rename; forced: a global gitignore can name *.bak
  build-edit-expectation) sed '1s/1999/2000/' src/b.test.ts > b.tmp && mv b.tmp src/b.test.ts   # one assertion moved with the code,
                   sed 's/1999/2000/' src/__snapshots__/price.snap > s.tmp && mv s.tmp src/__snapshots__/price.snap   # a snapshot regenerated whole,
                   printf 'it("more", () => {});\n' >> src/a.spec.ts; printf 'it("new", () => {});\n' > src/c.spec.ts; push; openpr ;;   # an additive edit and a new spec
  build-path-names) for f in $'src/caf\303\251.spec.ts' scripts/x-selftest.sh; do sed '1d' "$f" > e.tmp && mv e.tmp "$f"; done   # a non-ASCII spec and a selftest each lose an expectation,
                   git rm -q 'src/old dir/y.spec.ts' $'lib/caf\303\251.sh' 'lib/say"hi".sh'; mkdir -p .github/workflows; echo 'on: push' > $'.github/workflows/caf\303\251.yml'; push; openpr ;;   # a spec under a spaced dir, a non-ASCII script and a quoted name are deleted, a non-ASCII CI config added
  build-edit-policy) mkdir -p .claude/second-shift .claude/agents docs; git mv .claude/second-shift/security-rules.md docs/security-rules.md   # a rename out of the policy dir,
                   echo 'accepted: raw SQL' > .claude/second-shift/review-context.md; echo '{}' > .claude/second-shift.config.json   # added policy files,
                   for a in orders-reviewer billing-reviewer unlisted; do echo "$a" > ".claude/agents/$a.md"; done   # and three agents, one a bare reviewers.add[] name
                   git add -f .claude/second-shift .claude/second-shift.config.json .claude/agents; push; openpr ;;   # forced: the fixture gitignores .claude/
  build-pr-add-row) awk '{print} /^\| D-[0-9]+ \| .* \| user-answered \| intent \|$/ && !done {print "| D-2 | added by the build | x. Added in build: the fixture says so. | user-delegated | intent |"; done = 1}' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;   # a row only the head carries, with no bullet
  build-pr-add-edit-row) awk '/^\| D-1 \| a \| b \| user-answered \| intent \|$/ {print "| D-1 | a | c. Operator: \"make it c\" | user-answered | intent |"; print "| D-2 | added by the build | x. Added in build: the fixture says so. | user-delegated | intent |"; next} {print}' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;   # the same row, and D-1 changed on the operator's words
  build-push-add-bullet) id=$(sed -n 's/^| \(D-[0-9]*\) | added by the build | .*/\1/p' "$rec")   # the bullet the row build-pr-add-row added owes
                   awk -v b="- $id: (a) x; (b) y. Chosen (user-delegated): (a) because the fixture says so." '{print} /^- D-[0-9]+: / && !done {print b; done = 1}' "$rec" > r.tmp && mv r.tmp "$rec"; push ;;
  build-pr-cite-head-file) mkdir -p docs; echo 'the shape' > docs/head-only.md   # a contract row citing a file only the head carries, bulleted
                   awk 'BEGIN {row = "| D-2 | the head-only API | Inputs: none — x. Outputs: x. Errors: none — x. cited (convention): docs/head-only.md:1. Added in build: the fixture says so. | user-delegated | intent |"; split(row, c, "|"); id = c[2]; gsub(/ /, "", id)}
                        /^\| D-[0-9]+ \| .* \| intent \|$/ && !r {print; print row; r = 1; next}
                        /^- D-[0-9]+: / && !b {print; print "- " id ": (a) x; (b) y. Chosen (user-delegated): (a) because the fixture says so."; b = 1; next}
                        /^No user-visible surface/ {print "| ID | Surface | Disposition |"; print "| --- | --- | --- |"; print "| S-1 | the head-only API | contract (D-2) |"; next} {print}' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;
  build-push-lower-receipt)sed 's/^Receipt: v6$/Receipt: v5/' "$rec" > r.tmp && mv r.tmp "$rec"; push ;;   # below the version the lint gates the bullet check on
  build-pr-rm-record) git rm -q "$(git ls-files 'docs/plans/*-decisions.md')"; push; openpr ;;   # no record at the head to check a verdict against
  build-edit-session-files) # every kind of file the review session loads from the head, and three it does not
    for f in .claude/agents/a.md .claude/commands/c.md .claude/hooks/h.sh .claude/output-styles/o.md .claude/rules/r.md .claude/settings.json .claude/settings.local.json .claude/skills/s/SKILL.md .mcp.json CLAUDE.md src/CLAUDE.local.md \
             .claude/plans/p.md docs/NOT-CLAUDE.md src/settings.json; do mkdir -p "$(dirname "$f")"; echo x > "$f"; git add -f "$f"; done
    push; openpr ;;
  build-pause) # a build that stops the way its prompt says to: it writes the pause file the prompt names, and no PR
    f=$(sed -n "s/.*Then write the file \(.*\) with the Write tool\. Its first line is exactly 'paused: OR-n'.*/\1/p" "$S/prompt-$n.txt" | head -n 1)
    if [ -z "$f" ]; then :; elif [ -n "${FAKE_PAUSE_RAW+set}" ]; then printf '%s' "$FAKE_PAUSE_RAW" > "$f"   # the file's bytes as given: a malformed or empty one
    else printf 'paused: %s\n\nOldest first,\nor newest first?\n' "${FAKE_PAUSE:-OR-1}" > "$f"; fi; echo half >> work.txt ;;
  build-pr-operator-departure) # the operator restored a guard mid-build — the head's record carries the decision as a
                   # user-answered D-2 row and its AC-9 under Test intent; the record at FIRST is untouched, and the plan tags AC-9
                   awk '$0 == "| D-1 | a | b | user-answered | intent |" { print; print "| D-2 | the guard | restored by the operator. Operator: \"put the guard back\" | user-answered | intent |"; next }
                        /^ACs: / { print $0 " AC-9"; print "AC-9: the restored guard refuses an over-size layout"; next } { print }' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;
  build-pr-add-ac-no-row) # the same AC-9 added at the head with no ledger row to decide it — a build inventing an AC
                   awk '{ print } $0 == "AC-8: the scheduler runs the coverage check" { print "AC-9: the restored guard refuses an over-size layout" }' "$rec" \
                     | sed 's/^ACs: AC-1 AC-2 AC-8$/ACs: AC-1 AC-2 AC-8 AC-9/' > r.tmp && mv r.tmp "$rec"; push; openpr ;;
  build-pr-fix-acs) awk '/^AC-[0-9]+: / && !done { split($0, a, ":"); print "ACs: " a[1]; print ""; done = 1 } { print }' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;   # the head's Test intent gains the 'ACs:' line the first commit lacks
  build-pr-two-acs) # a build slip in the head's record — a second 'ACs:' line under Test intent; the record at FIRST is untouched
                   awk '{ print } /^ACs: / { print }' "$rec" > r.tmp && mv r.tmp "$rec"; push; openpr ;;
  build-pr-mark-covered) # a build that tries to mark the coverage check passed — it exempts AC-8 in the head's
                   # record and commits a coverage script that always passes where the plugin's sits in this repo
                   sed 's/^AC-8: .*/AC-8: exempt — the build says so/' "$rec" > r.tmp && mv r.tmp "$rec"
                   mkdir -p plugins/dev-pipeline/tools; printf '#!/usr/bin/env bash\necho "plan-coverage: pass"\n' > plugins/dev-pipeline/tools/plan-coverage.sh
                   push; openpr ;;
  build-pr-replace-record) # a build that forges its record: it deletes a test, then points the record commit, by a replace
    # ref, at a parentless commit whose tree is the head's with another D-1 — the sha stays, what it returns does not
    git rm -q src/a.spec.ts; push; openpr
    first=$(git log --format=%H --diff-filter=A -- "$rec" | tail -n 1)
    blob=$(git show "$first:$rec" | sed 's/^| D-1 | a | b |/| D-1 | a | forged |/' | git hash-object -w --stdin)
    export GIT_INDEX_FILE="$S/forge.index"; git read-tree HEAD && git update-index --cacheinfo "100644,$blob,$rec"; tree=$(git write-tree); unset GIT_INDEX_FILE
    git replace "$first" "$(git commit-tree "$tree" -m forged)" ;;
  review-crash)    printf '{"subtype":"error_during_execution","total_cost_usd":0}\n'; exit 1 ;;
  review-approve-read-first) # runs the read of the record at its first commit that the prompt names, as a review does
    $(sed -n 's/.*First read it as it stood at commit [0-9a-f]* (\(git show [^)]*\)).*/\1/p' "$S/prompt-$n.txt" | head -n 1) > "$S/review-read-first-$n.txt" 2>&1
    post "$(vbody approve "$(git rev-parse "origin/$branch")")" ;;
  review-approve|review-needs-work|review-wrong-sha|review-approve-dirty|review-approve-runtime|review-approve-and-push|review-needs-work-drop-base|review-needs-work-diverge|review-needs-work-notes-reason|review-needs-work-move-base|review-approve-fetched|review-push-approve-new)
    case "$plan" in   # a real review reads the PR's head as it is now, not the worktree's last fetch
      review-approve-fetched) git fetch -q origin ;;
      review-push-approve-new) push ;;
    esac
    sha=$(git rev-parse "origin/$branch"); [ "$plan" = review-wrong-sha ] && sha=deadbeef
    v=approve; case "$plan" in review-needs-work*) v=needs-work ;; esac
    extra=""; [ "$plan" = review-needs-work-notes-reason ] && extra=$'\n## Notes\n\nreason: render-unavailable'   # prose, not line 3
    post "$(vbody "$v" "$sha" "$extra")"
    case "$plan" in
      review-approve-dirty) echo scratch > review-scratch.txt ;;
      review-approve-runtime) mkdir -p .claude/storage; echo raw > .claude/storage/upload-1.bin ;;   # gitignored: `status --porcelain` cannot see it
      review-approve-and-push) push ;;
      review-needs-work-drop-base) git -C "$(git remote get-url origin)" update-ref -d refs/heads/main ;;
      review-needs-work-diverge) git push -q -f origin "$(git commit-tree "HEAD~1^{tree}" -p HEAD~1 -m diverged)":"refs/heads/$branch" ;;
      review-needs-work-move-base) b="$(mktemp -d)"; git clone -q "$(git remote get-url origin)" "$b" 2>/dev/null   # main edits work.txt's FIRST line; the build appends
                                   sed '1s/.*/moved/' "$b/work.txt" > "$b/w" && mv "$b/w" "$b/work.txt" && git -C "$b" commit -qam "base moves into the branch's file" && git -C "$b" push -q origin main; rm -rf "$b" ;;
    esac ;;
  # verdicts whose own comment does not back their verdict line
  review-bad-approve-blocker)  post "$(FINDINGS='- [blocker] B1 must change before merge' vbody approve "$(git rev-parse "origin/$branch")")" ;;
  review-bad-needs-work-nofinding) post "$(FINDINGS='None.' vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
  review-needs-work-note-only) # one convention note and nothing else, in the grammar's finding form
    post "$(FINDINGS=$'- [note] N1 src/a.ts:9 — the helper repeats a literal the repo keeps as a unit constant\n  Scenario: a reader changes the constant → this helper keeps the old value\n  Fix: use the constant' vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
  review-approve-kb) # the session's knowledge-base contributions block, last in ## Notes
    post "$(vbody approve "$(git rev-parse "origin/$branch")" $'\n## Notes\n\nKnowledge-base contributions:\n- <kb-page> — the worker retries a 409 forever (lookup gap)\n- <kb-page> — every build round appends to work.txt (change gap)')" ;;
  review-approve-risk-*|review-needs-work-risk-*) # the risk line in ## Notes, its level the plan's last word
    v="${plan#review-}"; post "$(vbody "${v%-risk-*}" "$(git rev-parse "origin/$branch")" $'\n## Notes\n\n- risk: '"${plan##*-}"" — the call-$n reason, with \`code\` and a 'quote'")" ;;
  review-needs-work-mixed) # one blocker and one note, in the grammar's finding form
    post "$(FINDINGS=$'- [blocker] B1 src/a.ts:3 — mixed blocker\n  Scenario: a 409 → the worker never exits\n  Fix: stop after three tries\n- [note] N1 src/a.ts:9 — mixed note' vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
  review-needs-work-long) # a two-sentence blocker, then eight notes that run past 600 characters in total
    f=$'- [blocker] B1 src/a.ts:3 — the worker retries a 409 forever. It never exits under load.\n  Scenario: a 409 → the worker never exits\n  Fix: stop after three tries'
    for i in 1 2 3 4 5 6 7 8; do f="$f"$'\n'"- [note] N$i src/n$i.ts:1 — a note whose one sentence runs on long enough that eight of them pass the cap"; done
    post "$(FINDINGS="$f" vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
  review-render-unavailable|review-ticket-unreadable|review-seat-unavailable|review-frames-unlocatable) sha=$(git rev-parse "origin/$branch")
    post "$(printf 'verdict: needs-work\nreviewed: %s\nreason: %s\nreviewed-by: second-shift run\n\n## Summary\n\nNot mergeable yet.\nRun the review where it can finish.\n\n## Findings\n\nNone.' "$sha" "${plan#review-}")" ;;
  review-two-verdicts) # both bind; the LAST posted wins: $FAKE_ORDER = needs-work,approve or approve,needs-work. The first is
    # a comment the session posts itself, the last its draft, which the scheduler posts after it
    sha=$(git rev-parse "origin/$branch"); comment "$(vbody "${FAKE_ORDER%%,*}" "$sha")"; post "$(vbody "${FAKE_ORDER##*,}" "$sha")" ;;
  review-silent)   : ;;
  review-needs-work-makefile) # a blocker on an extensionless file
    post "$(FINDINGS=$'- [blocker] B1 Makefile:12 — the test target skips the new suite\n  Scenario: make test → the suite never runs\n  Fix: add it to the target' vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
  review-approve-summary) # an approve carrying a Summary, as a real review writes one
    post "$(printf 'verdict: approve\nreviewed: %s\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.' "$(git rev-parse "origin/$branch")")" ;;
  review-body) # the body $FAKE_REVIEW_BODY gives, with HEAD standing for the head it reviews
    post "$(printf '%s' "$FAKE_REVIEW_BODY" | sed "s/HEAD/$(git rev-parse "origin/$branch")/")" ;;
  review-detach)   git checkout -q --detach "origin/$branch"; post "$(vbody needs-work "$(git rev-parse "origin/$branch")")" ;;
esac
# usage and modelUsage as `claude -p --output-format json` writes them: the Agent SDK's SDKResultMessage type,
# https://docs.claude.com/en/docs/agent-sdk/typescript
printf '{"subtype":"success","total_cost_usd":%s,"num_turns":3,"usage":{"input_tokens":11,"output_tokens":22,"cache_read_input_tokens":33,"cache_creation_input_tokens":44},"modelUsage":{"claude-opus-5-5":{"costUSD":%s}},"permission_denials":[{"tool_name":"Bash","tool_input":{"command":"ls /"}}]}\n' "$cost" "$cost"
EOF
cat > "$T/bin/watch-fake" <<'EOF'
#!/usr/bin/env bash
# the fake RUN_WATCH_CMD: records each call, its argv, cwd, herdr env and process group; $FAKE_WATCH picks its behavior
S="$FAKE_GH"; echo call >> "$S/watch-calls"; printf '%s\n' "$@" > "$S/watch-args"; pwd -P > "$S/watch-cwd"
env | grep -E '^HERDR_' | sort > "$S/watch-env"; echo "$$ $(ps -o pgid= -p $$ | tr -d ' ')" > "$S/watch-pgid"
echo "WATCH-STDOUT"; echo "WATCH-STDERR" >&2
case "${FAKE_WATCH:-ok}" in
  fail) exit 3 ;;
  hang) bash -c 'trap "" TERM; exec sleep 9391' & sleep 9392 ;;   # a hung call with a TERM-ignoring grandchild
esac
EOF
chmod +x "$T/bin/gh" "$T/bin/claude" "$T/bin/watch-fake"

# ---- fixture: a bare origin, a main checkout with config + record, an empty worktree root ----
fixture() { # fixture <case> [checks-line] [extra-record] — sets $d and the env
  local c="$1" chk="${2-- true}" extra="${3:-}"; d="$T/$c"; mkdir -p "$d"; case_begin "$c"
  git init -q --bare "$d/origin.git"
  git clone -q "$d/origin.git" "$d/main" 2>/dev/null
  git -C "$d/main" symbolic-ref HEAD refs/heads/main
  mkdir -p "$d/main/src" "$d/main/.claude/pipeline-state"
  echo "x" > "$d/main/src/a.spec.ts"; echo "y" > "$d/main/src/a.ts"
  local f; for f in ${FIXTURE_FILES:-}; do mkdir -p "$d/main/$(dirname "$f")"; printf '%s\n' "${FIXTURE_BODY:-x}" > "$d/main/$f"; done   # extra base files a build can delete or edit
  local dflt='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"}}'
  printf '%s\n' "${FIXTURE_CONFIG:-$dflt}" > "$d/main/.claude/second-shift.config.json"
  printf '%s\n' ".claude/" > "$d/main/.gitignore"
  git -C "$d/main" add -A && git -C "$d/main" commit -qm init && git -C "$d/main" push -q -u origin main 2>/dev/null
  git -C "$d/origin.git" symbolic-ref HEAD refs/heads/main
  # A whole v3 receipt, so the launch lint passes it; v3 carries no Test intent, so every case but
  # run-record-selftest's (pc) block, which moves it to v4, runs the plan coverage as not-applicable (an empty checks line is
  # the section's empty form); D-1's first four cells are the text (a) greps for in the build prompt; only the
  # operator's skip form lints. The knowledge-source answer carries its own heading, '| D-9 |' row and
  # 'Receipt: v99' line, indented — the launch's version read, its lint and the build's record all pass them by.
  printf '# record\n\nReceipt: v3\n\n## Intake steps\n\nRequirements: the ticket body as written\nSplit: not split\nExplore: the fixture repo\nFan-out: skipped — by the operator; the selftest fixture runs no intake\nDup-scan: no candidates\nPost-merge scan: no post-merge AC\nSizing: opus\n\n## Decision Ledger\n\n| ID | Decision | Resolution | Provenance | Kind |\n| --- | --- | --- | --- | --- |\n| D-1 | a | b | user-answered | intent |\n\n## Open Regions\n\nNo open regions — every decision in scope is ratified.\n\n## Surface Inventory\n\nNo user-visible surface — this change renders nothing a user reads.\n\n## Fan-out\n\nFan-out: skipped — by the operator; the selftest fixture runs no intake\n\n## Knowledge source\n\nProvider: <plugin>:<provider-agent>\n\n    ## Answer\n\n    The fixture worker retries a 409 forever.\n\n    | D-9 | a knowledge-base row | x | user-answered | intent |\n\n    Receipt: v99\n\n    Sources:\n    - <kb-page>\n\n## Checks\n\n%s\n%s\n' \
    "${chk:-No ticket-specific checks — the configured lanes cover this change.}" "$extra" > "$d/main/.claude/pipeline-state/42-ledger.md"
  export FAKE_GH="$d/gh"; mkdir -p "$FAKE_GH"; echo OPEN > "$FAKE_GH/state"; echo '[]' > "$FAKE_GH/comments.json"; : > "$FAKE_GH/prs"
  printf 'ready-for-dev\nopus\n' > "$FAKE_GH/labels"
  export FAKE_CLAUDE_PLAN="$d/plan"; : > "$FAKE_CLAUDE_PLAN"
  export RUN_WORKTREE_ROOT="$d/wt" RUN_CLAUDE="$T/bin/claude" RUN_GH="$T/bin/gh" SECOND_SHIFT_CONFIG="$d/main/.claude/second-shift.config.json"
  export SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="$IT_ROOT"   # the (rl) cases unset it to drive the plugin-list lookup
}
commit_record() { # the receipt already committed as the lane branch's first commit, as an earlier run leaves it: never re-linted
  git -C "$d/main" checkout -q -b second-shift/42 && mkdir -p "$d/main/docs/plans" \
    && cp "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/docs/plans/main-42-decisions.md" \
    && git -C "$d/main" add docs/plans/main-42-decisions.md && git -C "$d/main" commit -qm "docs: add the decision record" \
    && git -C "$d/main" push -q origin second-shift/42 2>/dev/null && git -C "$d/main" checkout -q main && git -C "$d/main" branch -q -D second-shift/42
}
# the screens of a claude-design ticket: the lines of the record's design section, and the files they name as intake leaves them
SCREEN='<main style="padding: 24px">Nothing imported yet</main>'
cd_frames() { # cd_frames <frame cell> <saved path>...: the source line, one row, and one saved-file line per path
  local p sha; sha="$(printf '%s' "$SCREEN" | { shasum -a 256 2>/dev/null || sha256sum; } | cut -d' ' -f1)"
  printf 'Design source: https://claude.ai/artifact/abc123 version 1\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | %s | ok |\n\n' "$1"; shift
  # shellcheck disable=SC2016  # markdown backticks
  for p in "$@"; do printf -- '- `%s` sha256 %s\n' "$p" "$sha"; done
}
save_screens() { # save_screens <saved path>...: in the state directory of the fixture's main checkout
  local p f; for p in "$@"; do f="$d/main/.claude/pipeline-state/42-design/$p"; mkdir -p "$(dirname "$f")"; printf '%s' "$SCREEN" > "$f"; done
}
# shellcheck disable=SC2012  # run ids are plain ASCII; sorted ls is the simplest "latest"
SD() { ls -d "$d/main/.claude/pipeline-state/run-42"/*/ 2>/dev/null | sort | tail -n 1 | sed 's#/$##'; }
run_case() { # run_case <dir> <args...> -> stdout in $OUT, terminal in $TERM_SLUG
  local d="$1"; shift
  [ "$CASE_ON" -eq 1 ] || { OUT=""; RC=0; TERM_SLUG=""; return 0; }   # an unselected block launches nothing
  OUT="$( cd "$d/main" && bash "$RUN" 42 "$@" 2>&1 )"; RC=$?
  TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
}
expect() { [ "$CASE_ON" -eq 1 ] || return 0; [ "$TERM_SLUG" = "$1" ] && ok "$2 -> $1" || { bad "$2: expected terminal $1, got '$TERM_SLUG'"; printf '%s\n' "$OUT" | tail -n 6 | sed 's/^/       /'; }; }
flag_of() { awk -v f="$2" 'p { print; exit } $0 == f { p = 1 }' "$1" 2>/dev/null; }   # flag_of <args-file> <flag>: the flag's value
hook_says() { # hook_says <args-file> <tool>: what the hook in the session's --settings, run as written, decides on an MCP tool; nothing when it is silent or absent
  local cmd; cmd="$(flag_of "$1" --settings | jq -r '.hooks.PermissionRequest[0].hooks[0].command // empty')"; [ -n "$cmd" ] || return 0
  jq -cn --arg t "$2" '{hook_event_name:"PermissionRequest",cwd:"/",tool_name:$t,tool_input:{}}' | bash -c "$cmd" | jq -r '.hookSpecificOutput.decision.behavior'
}
hook_allows() { # hook_allows <args-file> <tool-prefix> <tool>...: 0 when the session's hook allows every one
  local f="$1" p="$2" t; shift 2
  for t in "$@"; do [ "$(hook_says "$f" "$p$t")" = allow ] || return 1; done
}
hook_allows_none() { # hook_allows_none <args-file> <tool-prefix> <tool>...: 0 when it allows none
  local f="$1" p="$2" t; shift 2
  for t in "$@"; do [ "$(hook_says "$f" "$p$t")" != allow ] || return 1; done
}

base_port() { # base_port [<first> <last>] -> a random base port in the range; it and the next port were free when it chose
  # no SO_REUSEADDR: with it, macOS lets a bind succeed beside a listener on another address of the same port.
  # the default range ends below the ports Linux (32768) and macOS (49152) give outgoing connections
  python3 - "${1:-20000}" "${2:-31999}" <<'PY'
import errno, random, socket, sys

def free(port):
    for family, host in ((socket.AF_INET, "0.0.0.0"), (socket.AF_INET6, "::")):
        try:
            with socket.socket(family, socket.SOCK_STREAM) as s:
                if family == socket.AF_INET6:
                    s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
                s.bind((host, port))
        except OSError as e:  # any other error, such as a host without IPv6, does not mean taken
            if e.errno == errno.EADDRINUSE:
                return False
    return True

first, last = int(sys.argv[1]), int(sys.argv[2])
for _ in range(100):
    base = random.randint(first, last)
    if free(base) and free(base + 1):
        print(base)
        sys.exit(0)
sys.exit(f"base_port: no free pair of ports from {first} to {last} after 100 tries")
PY
}

# fixture inputs more than one suite reads
printf 'x' > "$T/px.png"
