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

if [[ "$PASS" -eq 0 && "$FAIL" -eq 0 ]]; then
  echo "check-workflows-selftest: no workflow files found. PASS."
  exit 0
fi

echo "check-workflows-selftest ($PARSER): $PASS ok, $FAIL failed"
exit "$FAIL"
