#!/usr/bin/env bash
# check-workflows-selftest.sh — every .github/workflows/*.yml must parse as YAML.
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

# The release-scope step's own text, run with a fake `gh`. The response shape (merge_base_commit.sha, files[] with filename
# and status, at most 300 files) is https://docs.github.com/en/rest/commits/commits#compare-two-commits
SCOPE_DIR="$(mktemp -d)" || exit 1
trap 'rm -rf "$SCOPE_DIR"' EXIT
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

# The nightly report step, run as it stands in the workflow against a fake `gh` that answers from files.
# The fake applies --jq itself, so the step's own filter runs. Shapes: number is a --json field that
# https://cli.github.com/manual/gh_issue_list names.
# jobs[] with name, conclusion and steps is https://docs.github.com/en/rest/actions/workflow-jobs#list-jobs-for-a-workflow-run
# and a shard without a machine is recorded in `gh run view 51763202896 --attempt 1 --json jobs`. On an
# HTTP error `gh api` skips --jq and copies the response body to stdout (processResponse in
# https://github.com/cli/cli/blob/trunk/pkg/cmd/api/api.go).
STEP_DIR="$(mktemp -d)" || exit 1
trap 'rm -rf "$SCOPE_DIR" "$STEP_DIR"' EXIT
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
  "api repos/o/r/actions/runs/42/jobs?per_page=100")
    if [[ ! -s "$d/jobs.json" ]]; then
      echo '{"message":"Resource not accessible by integration","documentation_url":"https://docs.github.com/rest","status":"403"}'
      echo "gh: Resource not accessible by integration (HTTP 403)" >&2
      exit 1
    fi
    jq -r "$filter" "$d/jobs.json" ;;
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

# Only GitHub evaluates a job's `if:` expression, so this reads its text.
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

# The template's unclaim step, run as GitHub runs it: `bash -e`, from the checkout. gh exits 1 when a command
# fails: https://cli.github.com/manual/gh_help_exit-codes
UNCLAIM_DIR="$(mktemp -d)" || exit 1
trap 'rm -rf "$SCOPE_DIR" "$STEP_DIR" "$UNCLAIM_DIR"' EXIT
mkdir -p "$UNCLAIM_DIR/repo/.claude"
workflow_json "$PARSER" "$TEMPLATE_DIR/second-shift-unclaim.yml" | jq -r '.jobs.unclaim.steps[] | select(has("run")) | .run' > "$UNCLAIM_DIR/step.sh"
cat > "$UNCLAIM_DIR/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s|' "$@" >> "$UNCLAIM_CALLS"
echo >> "$UNCLAIM_CALLS"
[[ "$5" != "$UNCLAIM_FAILS" ]]
EOF
chmod +x "$UNCLAIM_DIR/gh"
expect_unclaim() { # expect_unclaim <label> <label whose removal fails> <exit code> <claimed name> <queue name>
  local rc want held=1
  : > "$UNCLAIM_DIR/calls"
  (cd "$UNCLAIM_DIR/repo" && PATH="$UNCLAIM_DIR:$PATH" UNCLAIM_CALLS="$UNCLAIM_DIR/calls" UNCLAIM_FAILS="$2" ISSUE_NUMBER=7 \
    bash -e "$UNCLAIM_DIR/step.sh") > "$UNCLAIM_DIR/log" 2>&1
  rc=$?
  want="$(printf 'issue|edit|7|--remove-label|%s|\n' "$4" "$5")"
  [[ "$rc" -eq "$3" && "$(cat "$UNCLAIM_DIR/calls")" == "$want" ]] && held=0
  check "unclaim: $1" "$held" "rc=$rc, calls: $(tr '\n' ' ' < "$UNCLAIM_DIR/calls")"
}
expect_unclaim "the default names with no config" "" 0 in-progress ready-for-dev
echo '{"tracker":{"type":"github"}}' > "$UNCLAIM_DIR/repo/.claude/second-shift.config.json"
expect_unclaim "the default names with a config that sets none" "" 0 in-progress ready-for-dev
echo '{"tracker":{"labels":{"claimed":"being built","queue":"queued"}}}' > "$UNCLAIM_DIR/repo/.claude/second-shift.config.json"
expect_unclaim "the names from the config" "" 0 "being built" queued
expect_unclaim "a failed first removal still runs the second, and the step is red" "being built" 1 "being built" queued
expect_unclaim "a failed second removal makes the step red" queued 1 "being built" queued

if [[ "$PASS" -eq 0 && "$FAIL" -eq 0 ]]; then
  echo "check-workflows-selftest: no workflow files found. PASS."
  exit 0
fi

echo "check-workflows-selftest ($PARSER): $PASS ok, $FAIL failed"
exit "$FAIL"
