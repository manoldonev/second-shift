#!/usr/bin/env bash
# check-workflows-selftest.sh — every .github/workflows/*.yml must parse as YAML and state the
# token permissions of each job.
#
# WHY THIS EXISTS: a workflow file with a YAML syntax error is rejected by GitHub with
# "Invalid workflow file" and simply does not run — so a broken ci.yml cannot be caught by
# a step inside ci.yml. It has to fail LOCALLY, before the push. This selftest is that gate.
#
# The bug that motivated it: an unquoted step name containing a colon-space —
#   - name: changelog trailer guard (plugins/** PRs carry Changelog:/Changelog: none)
# YAML reads the inner ': ' as a nested mapping and rejects the file. Quoting fixes it, and
# this parse catches the whole class.
#
# Deeper semantic checks (invalid `if:` expressions, unknown contexts, shellcheck over
# `run:` blocks) are actionlint's job and run in CI; this is the syntax floor that must hold
# on the maintainer's machine.
#
# No parser available is a FAILURE, never a skip: a silently-skipped gate is a false green
# (the lesson from the mis-shaped-setup-lane fix). Runs under the repo's *-selftest.sh loop.
set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || { echo "not in a git repo" >&2; exit 2; }

WORKFLOW_DIR=".github/workflows"
# The consumer workflow TEMPLATES are parsed by the same floor. They are shipped verbatim
# into a consumer's own .github/workflows/, so a syntax error in one is invisible here —
# it surfaces as an "Invalid workflow file" in somebody else's repo — and nothing else
# walks this directory: actionlint in CI is scoped to .github/workflows/ too.
TEMPLATE_DIR="plugins/second-shift/templates/consumer"
if [[ ! -d "$WORKFLOW_DIR" && ! -d "$TEMPLATE_DIR" ]]; then
  echo "check-workflows-selftest: no $WORKFLOW_DIR — nothing to check. PASS."
  exit 0
fi

# Resolve a YAML parser once. Prefer ruby (ships on macOS and GitHub runners); fall back to
# python3 + PyYAML. Neither ⇒ fail loudly with the install hint.
PARSER=""
if ruby -ryaml -e '' >/dev/null 2>&1; then
  PARSER="ruby"
elif python3 -c 'import yaml' >/dev/null 2>&1; then
  PARSER="python"
else
  echo "check-workflows-selftest: FAIL — no YAML parser available (tried: ruby -ryaml, python3 + PyYAML)." >&2
  echo "  Install one: 'brew install ruby' or 'python3 -m pip install pyyaml'." >&2
  echo "  This gate fails rather than skips: a workflow YAML error is invisible in CI (GitHub" >&2
  echo "  refuses to run the broken file), so an unchecked workflow is a false green." >&2
  exit 1
fi

parse_yaml() { # parse_yaml <file> -> 0 ok, non-zero + stderr on syntax error
  case "$PARSER" in
    ruby)   ruby -ryaml -e 'YAML.unsafe_load_file(ARGV[0]) rescue YAML.load_file(ARGV[0])' "$1" ;;
    python) python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]))' "$1" ;;
  esac
}

PASS=0
FAIL=0
for wf in "$WORKFLOW_DIR"/*.yml "$WORKFLOW_DIR"/*.yaml "$TEMPLATE_DIR"/*.yml "$TEMPLATE_DIR"/*.yaml; do
  [[ -f "$wf" ]] || continue
  if err="$(parse_yaml "$wf" 2>&1)"; then
    echo "  ok: $wf"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $wf" >&2
    echo "$err" | head -5 >&2
    FAIL=$((FAIL + 1))
  fi
done

# A template lands in repos that may require every action pinned to a commit SHA, where a tag
# needs a hand edit after each onboard.
for wf in "$TEMPLATE_DIR"/*.yml "$TEMPLATE_DIR"/*.yaml; do
  [[ -f "$wf" ]] || continue
  while IFS= read -r line; do
    echo "  FAIL: $wf: action not pinned to a commit SHA: ${line#"${line%%[![:space:]]*}"}" >&2
    FAIL=$((FAIL + 1))
  done < <(grep -E '^[[:space:]]*(-[[:space:]]+)?uses:' "$wf" | grep -vE 'uses:[[:space:]]*[^@[:space:]]+@[0-9a-f]{40}([[:space:]]|$)')
done

workflow_json() { # workflow_json <parser> <file> -> the workflow as JSON
  case "$1" in
    ruby)   ruby -ryaml -rjson -e 'w = (YAML.unsafe_load_file(ARGV[0]) rescue YAML.load_file(ARGV[0])); puts JSON.generate(w)' "$2" ;;
    python) python3 -c 'import sys,json,yaml; print(json.dumps(yaml.safe_load(open(sys.argv[1])), default=str))' "$2" ;;
  esac
}

# A job with no stated permissions runs with whatever default the repository has. ci.yml only
# verifies, so its jobs are also held to the scopes that their steps show a use for. The rules
# cannot see a scope that is missing: a `gh` call that needs one still fails only in CI.
# shellcheck disable=SC2016 # $ci, $top, $job and $p are jq variables
PERMISSION_RULES='
  .permissions as $top
  | .jobs | to_entries[] | .key as $job | .value
  | (.permissions // $top) as $p
  | (tostring | test("github\\.token|secrets\\.GITHUB_TOKEN")) as $token
  | any(.steps[]?; (.uses // "") | startswith("actions/checkout@")) as $checkout
  | if $p == null then "job \($job) has no stated permissions"
    elif $ci | not then empty
    else
      (if $p == "write-all" or (($p | type) == "object" and any($p[]; . == "write"))
        then "job \($job) has a write scope" else empty end),
      (if $token and .permissions == null
        then "job \($job) reads the token without its own permissions block" else empty end),
      (if ($token or $checkout | not) and $p != {}
        then "job \($job) uses no token, so its permissions must be {}" else empty end)
    end'

permission_problems() { # permission_problems <parser> <file> <is ci.yml: true|false> -> one line per problem
  workflow_json "$1" "$2" | jq -r --argjson ci "$3" "$PERMISSION_RULES"
}

for wf in "$WORKFLOW_DIR"/*.yml "$WORKFLOW_DIR"/*.yaml; do
  [[ -f "$wf" ]] || continue
  is_ci=false
  [[ "$(basename "$wf")" == ci.yml ]] && is_ci=true
  if ! problems="$(permission_problems "$PARSER" "$wf" "$is_ci" 2>&1)"; then
    problems="the permissions check could not read it: $problems"
  fi
  if [[ -z "$problems" ]]; then
    echo "  ok: $wf permissions"
    PASS=$((PASS + 1))
    continue
  fi
  while IFS= read -r line; do
    echo "  FAIL: $wf: $line" >&2
    FAIL=$((FAIL + 1))
  done <<<"$problems"
done

# The permission rules against sample workflows, with each parser this machine has.
SAMPLE="$(mktemp)" || exit 1
trap 'rm -f "$SAMPLE"' EXIT

expect_problems() { # expect_problems <label> <is ci.yml> <expected output> ; the workflow on stdin
  local got parser
  cat > "$SAMPLE"
  for parser in ruby python; do
    case "$parser" in
      ruby)   ruby -ryaml -e '' >/dev/null 2>&1 || continue ;;
      python) python3 -c 'import yaml' >/dev/null 2>&1 || continue ;;
    esac
    got="$(permission_problems "$parser" "$SAMPLE" "$2" 2>&1)"
    if [[ "$got" == "$3" ]]; then
      echo "  ok: sample ($parser): $1"
      PASS=$((PASS + 1))
    else
      echo "  FAIL: sample ($parser): $1: expected '$3', got '$got'" >&2
      FAIL=$((FAIL + 1))
    fi
  done
}

expect_problems "a job with no permissions anywhere" false "job b has no stated permissions" <<'EOF'
on: push
jobs:
  a: { permissions: {}, steps: [{ run: "true" }] }
  b: { steps: [{ run: "true" }] }
EOF
expect_problems "a write scope outside ci.yml" false "" <<'EOF'
on: push
permissions: { contents: write }
jobs:
  a: { steps: [{ run: "true" }] }
EOF
expect_problems "a write scope on a ci.yml job" true "job a has a write scope" <<'EOF'
on: push
permissions: { contents: read }
jobs:
  a: { permissions: { contents: write }, steps: [{ uses: actions/checkout@v5 }] }
EOF
expect_problems "write-all inherited by a ci.yml job" true "job a has a write scope" <<'EOF'
on: push
permissions: write-all
jobs:
  a: { steps: [{ uses: actions/checkout@v5 }] }
EOF
expect_problems "a ci.yml job that reads the token without its own block" true \
  "job a reads the token without its own permissions block" <<'EOF'
on: push
permissions: { contents: read }
jobs:
  a: { steps: [{ env: { GH_TOKEN: "${{ github.token }}" }, run: gh pr view }] }
EOF
expect_problems "a ci.yml job with a scope and no use for it" true \
  "job a uses no token, so its permissions must be {}" <<'EOF'
on: push
permissions: { contents: read }
jobs:
  a: { steps: [{ run: "true" }] }
EOF
expect_problems "a ci.yml that follows every rule" true "" <<'EOF'
on: push
permissions: { contents: read }
jobs:
  a: { steps: [{ uses: actions/checkout@v5 }] }
  b: { permissions: { pull-requests: read }, steps: [{ env: { GH_TOKEN: "${{ github.token }}" }, run: gh pr view }] }
  c: { permissions: {}, steps: [{ run: "true" }] }
EOF

# The release-scope step's own text, run with a fake `gh`. The response shape (merge_base_commit.sha, files[] with filename
# and status, at most 300 files) is https://docs.github.com/en/rest/commits/commits#compare-two-commits
SCOPE_DIR="$(mktemp -d)" || exit 1
trap 'rm -f "$SAMPLE"; rm -rf "$SCOPE_DIR"' EXIT
workflow_json "$PARSER" "$WORKFLOW_DIR/ci.yml" | jq -r '.jobs["release-scope"].steps[] | select(.id == "scope") | .run' > "$SCOPE_DIR/step.sh"
printf '#!/usr/bin/env bash\ncat "%s"\n' "$SCOPE_DIR/compare.json" > "$SCOPE_DIR/gh"
chmod +x "$SCOPE_DIR/gh"

expect_sweep() { # expect_sweep <label> <true|false> ; one '<status> <filename>' per line on stdin
  local got
  jq -Rn '{merge_base_commit: {sha: "abc"}, files: [inputs | split(" ") | {status: .[0], filename: .[1]}]}' > "$SCOPE_DIR/compare.json"
  : > "$SCOPE_DIR/output"
  PATH="$SCOPE_DIR:$PATH" GITHUB_REPOSITORY=o/r HEAD_SHA=def GITHUB_OUTPUT="$SCOPE_DIR/output" bash "$SCOPE_DIR/step.sh" > "$SCOPE_DIR/log" 2>&1
  got="$(tr '\n' ' ' < "$SCOPE_DIR/output")"
  if [[ "$got" == "base=abc sweep=$2 " ]]; then
    echo "  ok: release-scope: $1"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: release-scope: $1: expected sweep=$2, got '$got' ($(tr '\n' ' ' < "$SCOPE_DIR/log" | cut -c1-300))" >&2
    FAIL=$((FAIL + 1))
  fi
}

DERIVED="modified CHANGELOG.md
modified docs/onboarding.md
modified .claude-plugin/marketplace.json
modified plugins/a/.claude-plugin/plugin.json
added plugins/a/.claude-plugin/release"
CLEARED="removed docs/plans/app-7-decisions.md
removed docs/plans/app-7-plan.md"
records() { seq "$1" | sed 's|.*|removed docs/plans/app-&-plan.md|'; }

expect_sweep "derivation files only skip the sweep" false <<<"$DERIVED"
expect_sweep "derivation files and deleted records skip the sweep" false <<<"$DERIVED"$'\n'"$CLEARED"
expect_sweep "an added record runs it" true <<<"$DERIVED"$'\n'"added docs/plans/app-8-decisions.md"
expect_sweep "an edited record runs it" true <<<"$CLEARED"$'\n'"modified docs/plans/app-8-plan.md"
expect_sweep "another deleted file in the folder runs it" true <<<"$CLEARED"$'\n'"removed docs/plans/README.md"
expect_sweep "a deleted record in another folder runs it" true <<<"$CLEARED"$'\n'"removed docs/plans/archive/app-7-plan.md"
expect_sweep "any other deleted file runs it" true <<<"$CLEARED"$'\n'"removed scripts/a.sh"
expect_sweep "a list of 299 deleted records skips it" false < <(records 299)
expect_sweep "a list of 300 deleted records runs it" true < <(records 300)

# Steps that call `gh`, run as they stand in the workflow against a fake that answers from files. The
# fake applies --jq itself, so each step's own filter runs. Shapes: workflow_runs[] with head_sha,
# conclusion and html_url is https://docs.github.com/en/rest/actions/workflow-runs#list-workflow-runs-for-a-workflow
# (head_sha is a filter of that call); labels[].name and number are the --json fields that
# https://cli.github.com/manual/gh_pr_view and https://cli.github.com/manual/gh_issue_list name.
# jobs[] with name, conclusion and steps is https://docs.github.com/en/rest/actions/workflow-jobs#list-jobs-for-a-workflow-run
# and a shard without a machine is recorded in `gh run view 51763202896 --attempt 1 --json jobs`. On an
# HTTP error `gh api` skips --jq and copies the response body to stdout (processResponse in
# https://github.com/cli/cli/blob/trunk/pkg/cmd/api/api.go).
STEP_DIR="$(mktemp -d)" || exit 1
trap 'rm -f "$SAMPLE"; rm -rf "$SCOPE_DIR" "$STEP_DIR"' EXIT
CI_JSON="$(workflow_json "$PARSER" "$WORKFLOW_DIR/ci.yml")"
NIGHTLY_JSON="$(workflow_json "$PARSER" "$WORKFLOW_DIR/nightly-guards.yml")"
cat > "$STEP_DIR/gh" <<'EOF'
#!/usr/bin/env bash
d="$(dirname "$0")"
echo "$*" >> "$d/calls"
filter=. body=""
args=("$@")
for ((i = 0; i < $#; i++)); do
  case "${args[i]}" in
    --jq) filter="${args[i+1]}" ;;
    --body-file) body="${args[i+1]}" ;;
  esac
done
case "$1 $2" in
  "api repos/o/r/actions/workflows/nightly-guards.yml/runs?head_sha="*)
    jq --arg sha "${2##*head_sha=}" '{workflow_runs: map(select(.head_sha == $sha))}' "$d/runs.json" | jq -r "$filter" ;;
  "api repos/o/r/actions/runs/42/jobs?per_page=100")
    if [[ ! -s "$d/jobs.json" ]]; then
      echo '{"message":"Resource not accessible by integration","documentation_url":"https://docs.github.com/rest","status":"403"}'
      echo "gh: Resource not accessible by integration (HTTP 403)" >&2
      exit 1
    fi
    jq -r "$filter" "$d/jobs.json" ;;
  "pr view") jq -r "$filter" "$d/labels.json" ;;
  "issue list") jq -r "$filter" "$d/issues.json" ;;
  "issue comment" | "issue create") cp "$body" "$d/body" ;;
  *) echo "fake gh: unexpected call: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$STEP_DIR/gh"

check() { # check <label> <0 when it holds> [detail]
  if [[ "$2" -eq 0 ]]; then
    echo "  ok: $1"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $1${3:+: $3}" >&2
    FAIL=$((FAIL + 1))
  fi
}

# The jobs of a run, named as the workflow names them. Each job that is not a shard ended `failure`,
# so a step that counts one of them as a shard shows it.
run_jobs() { # run_jobs <workflow JSON> <shard job id> [success|failure|cancelled|no-machine per shard]...
  local workflow="$1" job="$2"
  shift 2
  # shellcheck disable=SC2016 # $job, $shard, $i and $ARGS are jq variables
  jq -c --arg job "$job" '.jobs[$job] as $shard
    | {jobs: ([$ARGS.positional | to_entries[] | .key as $i | {
          name: ($shard.name | sub("\\$\\{\\{ matrix\\.shard \\}\\}"; "\($shard.strategy.matrix.shard[$i])")),
          conclusion: (if .value == "no-machine" then "cancelled" else .value end),
          steps: (if .value == "no-machine" then [] else [{name: "Set up job"}] end)}]
        + [.jobs | to_entries[] | select(.key != $job)
          | {name: (.value.name // .key), conclusion: "failure", steps: [{name: "Set up job"}]}])}' \
    --args ${1+"$@"} <<<"$workflow"
}
pr_jobs() { run_jobs "$CI_JSON" selftests-bash32-shard ${1+"$@"}; }

jq -r '.jobs["selftests-bash32"].steps[0].run' <<<"$CI_JSON" > "$STEP_DIR/aggregate.sh"
RUN_AT_BASE='{"head_sha":"abc","conclusion":"success","html_url":"https://github.com/o/r/actions/runs/7"}'

expect_macos() { # expect_macos <label> <green|red> <text the log must hold> <shard result> <release PR> <sweep> <base swept> <runs> <labels> [jobs; the jobs API fails without it]
  local rc=0 got=green
  printf '%s' "${10:-}" > "$STEP_DIR/jobs.json"
  echo "$8" > "$STEP_DIR/runs.json"
  echo "$9" > "$STEP_DIR/labels.json"
  PATH="$STEP_DIR:$PATH" RESULT="$4" RELEASE_PR="$5" SWEEP="$6" BASE=abc BASE_SWEPT="$7" PR=5 \
    GH_REPO=o/r GITHUB_RUN_ID=42 bash "$STEP_DIR/aggregate.sh" > "$STEP_DIR/log" 2>&1 || rc=$?
  [[ "$rc" -eq 0 ]] || got=red
  [[ "$got" == "$2" ]] && grep -qF -- "$3" "$STEP_DIR/log"
  check "macOS aggregate: $1" "$?" "wanted $2 with '$3', got $got: $(tr '\n' ' ' < "$STEP_DIR/log" | cut -c1-400)"
}

SKIP_LABEL='{"labels":[{"name":"ci:skip-macos"}]}'
NO_LABEL='{"labels":[]}'
expect_macos "a derived release PR with no nightly run at its base is red" red "gh workflow run nightly-guards.yml --ref main" \
  skipped true false success '[]' "$NO_LABEL"
expect_macos "the red also names the command that runs the job again" red "gh run rerun 42 --failed" \
  skipped true false success '[]' "$NO_LABEL"
expect_macos "a green nightly run at another commit does not count" red "no green macOS sweep at the release base abc" \
  skipped true false success "[${RUN_AT_BASE/abc/def}]" "$NO_LABEL"
expect_macos "a red or unfinished nightly run at the base does not count" red "no green macOS sweep at the release base abc" \
  skipped true false success "[${RUN_AT_BASE/success/failure},{\"head_sha\":\"abc\",\"conclusion\":null,\"html_url\":\"u\"}]" "$NO_LABEL"
expect_macos "a derived release PR with a green nightly run at its base is green" green "https://github.com/o/r/actions/runs/7" \
  skipped true false success "[${RUN_AT_BASE/success/cancelled},$RUN_AT_BASE]" "$NO_LABEL"
expect_macos "a red main blocks a derived release PR that has a green nightly run" red "release-base-swept is failure" \
  skipped true false failure "[$RUN_AT_BASE]" "$NO_LABEL"
expect_macos "the label does not pass a derived release PR" red "no green macOS sweep" \
  skipped true false success '[]' "$SKIP_LABEL"
expect_macos "the label does not pass a release PR with other changes" red "Remove the label and push again" \
  skipped true true skipped "[$RUN_AT_BASE]" "$SKIP_LABEL"
expect_macos "a release PR whose shards no runner picked up is red, label or not" red "were cancelled" \
  cancelled true true skipped '[]' "$SKIP_LABEL"
expect_macos "a release PR with abandoned shards is red, label or not" red "were abandoned" \
  abandoned true true skipped '[]' "$SKIP_LABEL" "$(pr_jobs success no-machine success)"
expect_macos "a release PR that ran green shards is green" green "shards: success" \
  success true true skipped '[]' "$NO_LABEL"
expect_macos "the label passes another PR with skipped shards" green "passed by the ci:skip-macos label" \
  skipped false "" skipped '[]' "$SKIP_LABEL"
expect_macos "the label passes another PR with cancelled shards" green "passed by the ci:skip-macos label" \
  cancelled false "" skipped '[]' "$SKIP_LABEL" "$(pr_jobs success cancelled no-machine)"
expect_macos "the label passes another PR with abandoned shards" green "passed by the ci:skip-macos label" \
  abandoned false "" skipped '[]' "$SKIP_LABEL" "$(pr_jobs success no-machine success)"
expect_macos "the label does not pass a failed shard" red "shards: failure" \
  failure false "" skipped '[]' "$SKIP_LABEL" "$(pr_jobs success failure success)"
for result in abandoned cancelled; do
  expect_macos "the label does not pass a failed shard behind $result" red "shard 2/3): failure" \
    "$result" false "" skipped '[]' "$SKIP_LABEL" "$(pr_jobs no-machine failure success)"
done
expect_macos "the label does not pass abandoned shards that the jobs API does not name" red "no macOS shard" \
  abandoned false "" skipped '[]' "$SKIP_LABEL" "$(pr_jobs)"
expect_macos "the label does not pass abandoned shards when the jobs API fails" red "could not be read" \
  abandoned false "" skipped '[]' "$SKIP_LABEL"
expect_macos "another PR with cancelled shards and no label is red" red "shards: cancelled" \
  cancelled false "" skipped '[]' "$NO_LABEL" "$(pr_jobs success no-machine success)"
expect_macos "another PR with abandoned shards and no label is red" red "shards: abandoned" \
  abandoned false "" skipped '[]' "$NO_LABEL" "$(pr_jobs success no-machine success)"

# Only GitHub evaluates a job's `if:` and `env:` expressions, so these read their text.
for job in selftests-bash32-shard selftests-bash32; do
  jq -e --arg job "$job" '.jobs[$job].if | startswith("${{ !cancelled() && github.event_name == '\''pull_request'\''") and (contains("||") | not)' <<<"$CI_JSON" >/dev/null
  check "ci.yml: $job runs on pull requests only" "$?"
done
jq -e '(.jobs["selftests-bash32"].steps[0].env.RELEASE_PR | ltrimstr("${{ ") | rtrimstr(" }}")) as $release
  | (.jobs["release-scope"].if | gsub("\\s+"; " ") | sub(" $"; "")) == "github.event_name == '\''pull_request'\'' && " + $release' <<<"$CI_JSON" >/dev/null
check "ci.yml: the macOS aggregate and release-scope name the same release PR" "$?"
expect_report_if() { # expect_report_if <label> <workflow JSON> <the whole condition of file-issue-on-red>
  local got
  got="$(jq -r '.jobs["file-issue-on-red"].if | gsub("\\s+"; " ") | sub(" $"; "")' <<<"$2")"
  [[ "$got" == "$3" ]]
  check "$1" "$?" "$got"
}
expect_report_if "nightly-guards.yml: each result of the sweep except success is reported" "$NIGHTLY_JSON" \
  "always() && needs.macos-sweep.result != 'success'"
jq -e '[.permissions, .jobs[].permissions // empty] | map(select(tostring | test("write"))) == [{actions: "read", issues: "write"}]' <<<"$NIGHTLY_JSON" >/dev/null
check "nightly-guards.yml: only one job can write, and only issues" "$?"

jq -r '.jobs["file-issue-on-red"].steps[] | select(.id == "report") | .run' <<<"$NIGHTLY_JSON" > "$STEP_DIR/report.sh"
report() { # report <open issues JSON> [result of the sweep] [jobs; the jobs API fails without it]
  echo "$1" > "$STEP_DIR/issues.json"
  printf '%s' "${3:-}" > "$STEP_DIR/jobs.json"
  : > "$STEP_DIR/calls"; : > "$STEP_DIR/body"
  PATH="$STEP_DIR:$PATH" GH_REPO=o/r RUN_ID=42 SHA=0123456789abcdef RESULT="${2:-cancelled}" bash "$STEP_DIR/report.sh" > "$STEP_DIR/log" 2>&1
}
report '[{"number":9}]' && grep -q '^issue comment 9 ' "$STEP_DIR/calls" && ! grep -q '^issue create' "$STEP_DIR/calls"
check "nightly report: it comments on the open issue" "$?" "$(tr '\n' ' ' < "$STEP_DIR/calls")"
report '[]' && grep -q '^issue create --title nightly macOS sweep red @ 0123456789ab ' "$STEP_DIR/calls" && ! grep -q '^issue comment' "$STEP_DIR/calls"
check "nightly report: it files an issue when none is open" "$?" "$(tr '\n' ' ' < "$STEP_DIR/calls")"
grep -qF 'is:open "nightly macOS sweep red" in:title' "$STEP_DIR/calls"
check "nightly report: it looks for the title that it files" "$?"
# shellcheck disable=SC2016 # the backticks are markdown
grep -qF '`cancelled` on `0123456789ab`' "$STEP_DIR/body" && grep -qF 'https://github.com/o/r/actions/runs/42' "$STEP_DIR/body"
check "nightly report: the text gives the result, the commit and the run" "$?" "$(cat "$STEP_DIR/body")"

nightly_jobs() { run_jobs "$NIGHTLY_JSON" macos-sweep ${1+"$@"}; }
in_body() { grep -qF -- "$1" "$STEP_DIR/body"; }
report '[]' abandoned "$(nightly_jobs no-machine success cancelled)" && grep -q '^issue create' "$STEP_DIR/calls" \
  && in_body "No shard failed" && in_body "shard 1/3): got no machine" && in_body "shard 2/3): success" \
  && in_body "shard 3/3): cancelled" && ! in_body "file-issue-on-red"
check "nightly report: an abandoned sweep names the shard without a machine and says that none failed" "$?" "$(cat "$STEP_DIR/body")"
report '[{"number":9}]' abandoned "$(nightly_jobs no-machine failure success)" && grep -q '^issue comment 9 ' "$STEP_DIR/calls" \
  && in_body "shard 1/3): got no machine" && in_body "shard 2/3): failure" && ! in_body "No shard failed"
check "nightly report: an abandoned sweep that hides a failed shard names it" "$?" "$(cat "$STEP_DIR/body")"
report '[]' cancelled "$(nightly_jobs success cancelled success)" && in_body "shard 2/3): cancelled" && ! in_body "No shard failed"
check "nightly report: a shard cancelled on its machine does not read as one without a machine" "$?" "$(cat "$STEP_DIR/body")"
report '[]' abandoned && grep -q '^issue create' "$STEP_DIR/calls" && in_body "could not be read" \
  && ! in_body "No shard failed" && ! in_body "not accessible"
check "nightly report: it files the issue when the jobs API fails" "$?" "$(cat "$STEP_DIR/body")"
report '[]' abandoned "$(nightly_jobs)" && grep -q '^issue create' "$STEP_DIR/calls" && in_body "could not be read" \
  && ! in_body "No shard failed"
check "nightly report: an answer without a shard reads as shards that could not be read" "$?" "$(cat "$STEP_DIR/body")"

TOPOLOGY_JSON="$(workflow_json "$PARSER" "$WORKFLOW_DIR/install-topology.yml")"
expect_report_if "install-topology.yml: a failure is reported on each trigger, another result only outside a pull request" "$TOPOLOGY_JSON" \
  "always() && (contains(needs.*.result, 'failure') || (github.event_name != 'pull_request' && (needs.install-topology.result != 'success' || needs.install-topology-bash32.result != 'success')))"
jq -r '.jobs["file-issue-on-red"].steps[0].run' <<<"$TOPOLOGY_JSON" > "$STEP_DIR/topology.sh"
topology_report() { # topology_report <ubuntu result> <macOS result> [ubuntu RED lines]
  echo '[]' > "$STEP_DIR/issues.json"
  : > "$STEP_DIR/calls"; : > "$STEP_DIR/body"
  PATH="$STEP_DIR:$PATH" GH_REPO=o/r RUN_ID=42 SHA=0123456789abcdef UBUNTU_RESULT="$1" BASH32_RESULT="$2" \
    UBUNTU_RED="${3:-}" BASH32_RED="" bash "$STEP_DIR/topology.sh" > "$STEP_DIR/log" 2>&1 \
    && grep -q '^issue create --title install-topology guard red @ 0123456789ab ' "$STEP_DIR/calls"
}
topology_report success abandoned && in_body "No job failed" && in_body "install-topology-bash32 (macos, bash 3.2)" \
  && in_body "got no machine" && ! in_body "guard failed" && ! in_body "(ubuntu)"
check "install-topology report: a job without a machine is named, and the guard did not fail" "$?" "$(cat "$STEP_DIR/body")"
topology_report failure abandoned "RED: a-selftest.sh" && in_body "guard failed" && in_body "RED: a-selftest.sh" \
  && in_body "got no machine" && ! in_body "No job failed"
check "install-topology report: a failed job beside a job without a machine" "$?" "$(cat "$STEP_DIR/body")"
# shellcheck disable=SC2016 # the backticks are markdown
topology_report cancelled success && in_body "No job failed" && in_body '`cancelled`' && in_body "(ubuntu)" \
  && ! in_body "got no machine" && ! in_body "bash32"
check "install-topology report: a job with another result is named with it" "$?" "$(cat "$STEP_DIR/body")"

GUARD_TREE="$STEP_DIR/guard-tree"
mkdir -p "$GUARD_TREE/tools" "$GUARD_TREE/plugins/small/.claude-plugin"
cp tools/install-topology-selftest.sh "$GUARD_TREE/tools/"
echo '{"name": "small", "version": "1.0.0"}' > "$GUARD_TREE/plugins/small/.claude-plugin/plugin.json"
cat > "$GUARD_TREE/plugins/small/small-selftest.sh" <<'EOF'
echo "  ✓ tool errors are counted"
echo "  ✗ the first failing case"
echo "  ✗ the second failing case"
for i in $(seq 25); do echo "  ✓ passing case $i"; done
exit 1
EOF
bash "$GUARD_TREE/tools/install-topology-selftest.sh" > "$STEP_DIR/guard.log" 2>&1
GUARD_RC=$?
bash "$GUARD_TREE/plugins/small/small-selftest.sh" | sed 's/^/log: /' > "$STEP_DIR/suite.log"
[[ "$GUARD_RC" -eq 1 ]] && grep '^log: ' "$STEP_DIR/guard.log" | cmp -s - "$STEP_DIR/suite.log"
check "install-topology guard: the whole output of a red suite is in its log" "$?" "exit $GUARD_RC: $(cat "$STEP_DIR/guard.log")"
grep -qxF "  RED:   plugins/small/small-selftest.sh — rc=1 — ✗ the first failing case" "$STEP_DIR/guard.log"
check "install-topology guard: the RED line quotes the first ✗ line, not a passing line with the word error" "$?" "$(cat "$STEP_DIR/guard.log")"

if [[ "$PASS" -eq 0 && "$FAIL" -eq 0 ]]; then
  echo "check-workflows-selftest: no workflow files found. PASS."
  exit 0
fi

echo "check-workflows-selftest ($PARSER): $PASS ok, $FAIL failed"
exit "$FAIL"
