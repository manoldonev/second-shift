#!/usr/bin/env bash
# ledger-lint-selftest.sh — deterministic checks for ledger-lint.sh (mirrors the
# House selftest culture: fixture + inline mutants, pass/fail counters,
# exit code = number of failures).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINT="$HERE/ledger-lint.sh"
FIX="$HERE/ledger-lint-fixtures"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

lint() { # lint [--receipt] <file> — the one launch for an input; sets rc, out, err
  rc=0
  out=$(bash "$LINT" "$@" 2>"$TMP/stderr" </dev/null) || rc=$?
  err=$(cat "$TMP/stderr")
}
expect() { # expect <name> <exit code> [text of the violation]
  if [[ "$rc" -eq "$2" ]] && { [[ -z "${3:-}" ]] || grep -qF -- "$3" <<< "$err"; }; then
    pass "$1 → $2${3:+, named}"
  else
    fail "$1 — rc=$rc out=$out err=$err"
  fi
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Receipt mode reads `design.provider` from SECOND_SHIFT_CONFIG, else from the config in the
# receipt's own checkout — and the operator's shell exports the first, while the fixtures sit
# in this repo's checkout. Pin it to a config with no provider, so no case reads a machine's
# setup; the design cases below point it at their own.
printf '{}\n' > "$TMP/config-no-design.json"
printf '{"design":{"provider":"figma"}}\n' > "$TMP/config-design.json"
export SECOND_SHIFT_CONFIG="$TMP/config-no-design.json"

echo "[ledger-lint-selftest] the plan ledger"

lint "$FIX/valid-ledger.md"
expect "(ll-a) valid ledger (5 rows, all provenance values)" 0
grep -q "5 ledger row(s)" <<< "$out" && pass "(ll-c) row count reported" || fail "(ll-c) row count — got: $out"
lint "$FIX/empty-form-ledger.md"
expect "(ll-b) explicit empty form" 0

# Each row: the case, the sed expression that breaks the valid ledger, the violation.
while IFS='~' read -r name change want; do
  sed "$change" "$FIX/valid-ledger.md" > "$TMP/mutant.md"
  lint "$TMP/mutant.md"
  expect "$name" 1 "$want"
done <<'EOF'
(ll-d) missing section~/^## Decision Ledger$/d~missing mandated section: Decision Ledger
(ll-e) 'assumed' provenance~s/user-answered/assumed/~provenance 'assumed' not in
(ll-f) empty Resolution~s/| 409 |/|  |/~empty Resolution cell
(ll-h) duplicate D-n id~s/| D-2 |/| D-1 |/~duplicate ledger rows
(ll-l) uncited ticket-sourced row~s|, per the operator.s comment https://example.invalid/tracker/PROJ-9999#comment-7||~cite the source comment by URL
EOF

plan_case() { # plan_case <name> <exit code> <violation> <line of the ledger section>...
  local name="$1" code="$2" want="$3"; shift 3
  printf '%s\n' '# P' '## Decision Ledger' '| ID | Decision | Resolution | Provenance |' '| --- | --- | --- | --- |' "$@" > "$TMP/plan.md"
  lint "$TMP/plan.md"
  expect "$name" "$code" "$want"
}
PLAN_ROW='| D-1 | Rate limit for the import endpoint | 100/min | user-answered |'
plan_case "(ll-g) malformed 3-column row" 1 'malformed ledger row' '| D-1 | x | user-answered |'
plan_case "(ll-i) no rows and no empty form" 1 'no rows and no explicit empty form' '' 'some prose, no empty form.'
plan_case "(ll-pf) the plain ledger empty form" 0 '' '' 'No decisions to record. The code settles every choice.'
plan_case "(ll-k) an apostrophe in the cells" 0 '' "| D-1 | user's choice of index | it's a partial unique index | user-answered |"
# xargs parses quoting and aborts on each of these, so a trim built on it would crash the ExitPlanMode hook.
plan_case "(ll-m) double quotes, a backslash and an unmatched quote in the cells" 0 '' '| D-1 | use "double quotes" | a back\slash and an unmatched '"'"' | codebase-derived |'
# The section breaks every rule that the receipt mode has for it: with no broken row, "not read" and "found nothing" look the same.
plan_case "(ll-as) a malformed Surface Inventory in an in-plan ledger, default mode" 0 '' "$PLAN_ROW" '' '## Surface Inventory' \
  '| ID | Surface | Disposition |' '| --- | --- | --- |' '| S-1 |  | probably fine |' '| S-1 | Loading state | decided (D-9) |'

lint; expect "(ll-j) no argument" 2
lint "$TMP/does-not-exist.md"; expect "(ll-j) missing file" 2
lint --recipe "$FIX/valid-receipt.md"; expect "(ll-z) unknown option" 2

lint --help
[[ "$rc" -eq 0 ]] && grep -q 'Exit: 0 clean, 1 violations' <<< "$out" && ! grep -q '^set -euo pipefail' <<< "$out" \
  && pass "(ll-af) --help prints through the last header line and stops before the code" \
  || fail "(ll-af) --help did not print exactly the header — rc=$rc out=$out"

echo "[ledger-lint-selftest] receipt mode (--receipt): the provenance bar"

# The receipt fixture, reduced to the one row each case mutates, so a case's
# failure names a single cause. Built from the fixture rather than hand-written
# so a schema drift in the fixture surfaces here too.
receipt_with() { # receipt_with <ledger-rows-file> <open-rows-block> [surface-block] [checks-block] [fanout-block]
  printf '%s\n' '# R' '## Decision Ledger' \
    '| ID  | Decision | Resolution | Provenance | Kind |' \
    '| --- | -------- | ---------- | ---------- | ---- |'
  cat "$1"
  printf '\n%s\n' '## Open Regions'
  printf '%s\n' "$2"
  printf '\n%s\n' '## Surface Inventory'
  printf '%s\n' "${3-$SURFACE_EMPTY}"
  printf '\n%s\n' '## Checks'
  printf '%s\n' "${4-$CHECKS_EMPTY}"
  printf '\n%s\n' '## Fan-out'
  printf '%s\n' "${5-$FANOUT_SKIPPED}"
}

# The explicit empty forms, spelled once each. Cases that are not ABOUT open
# regions (or surfaces) use them so their failure cannot be an open-region or
# surface failure in disguise. SURFACE_EMPTY is `receipt_with`'s default third
# argument, so every case predating the Surface Inventory section keeps naming
# exactly one cause.
OPEN_EMPTY='No open regions. Every decision in scope is settled.'
SURFACE_EMPTY='No user-visible surface — this change renders nothing a user reads.'
CHECKS_EMPTY='No ticket-specific checks. The configured checks cover this change.'
FANOUT_SKIPPED='Fan-out: skipped — by the operator; this receipt exercises another section.'

# The fixture receipt holds every Kind value and every legal pairing. Its knowledge source answer carries a
# heading, a '| D-9 |' row and a 'Receipt: v1' line, all indented: the counts show that none of them is read as the receipt's.
lint --receipt "$FIX/valid-receipt.md"
expect "(ll-o) valid receipt (6 rows, 3 kinds, 2 open regions)" 0
for count in '(ll-p) 2 open region(s)' '(ll-p) 3 surface(s)' '(ll-ck1) 2 check(s)' '(ll-fo1) 4 fan-out item(s)' '(ll-rv1) 7 intake step(s)' '(ll-rv1) receipt v4' \
  '(ll-ks1) 6 ledger row(s)' '(ll-ks1) knowledge source: provider' '(ll-ti1) test intent: 3 AC(s), 1 exempt'; do
  grep -qxF "ledger-lint: ${count#* }" <<< "$out" && pass "$count, reported" || fail "$count — got: $out"
done

row_case() { # row_case <name> <the ledger row from its Resolution on> <open regions> <exit code> [violation]
  receipt_with <(printf '%s\n' "| D-1 | Rate limit for the import endpoint | $2 |") "$3" > "$TMP/row-case.md"
  lint --receipt "$TMP/row-case.md"
  expect "$1" "$4" "${5:-}"
}
SETTLED='100/min | user-answered | intent'
PARKED='parked under OR-1 | deferred | open'
OR1='| OR-1 | Rate limiting policy | pause-and-ask |'
printf '%s\n' "| D-1 | Rate limit for the import endpoint | $SETTLED |" > "$TMP/settled.md"

row_case "(ll-q) intent row backed by 'codebase-derived'" '100/min | codebase-derived | intent' "$OPEN_EMPTY" 1 "kind 'intent' requires provenance"
row_case "(ll-q) intent row backed by 'deferred'" '100/min | deferred | intent' "$OPEN_EMPTY" 1 "kind 'intent' requires provenance"
row_case "(ll-r) intent row backed by 'user-answered'" "$SETTLED" "$OPEN_EMPTY" 0
grep -q "0 check(s)" <<< "$out" && pass "(ll-ck3) the Checks empty form counts no check" || fail "(ll-ck3) checks empty form — out=$out"
row_case "(ll-rt) intent row backed by a cited 'ticket-sourced'" '100/min, per https://example.invalid/tracker/PROJ-9999#comment-7 | ticket-sourced | intent' "$OPEN_EMPTY" 0
row_case "(ll-rt) uncited 'ticket-sourced' intent row" '100/min | ticket-sourced | intent' "$OPEN_EMPTY" 1 "cite the source comment by URL"
grep -q 'FAIL — 1 violation(s)' <<< "$err" || fail "(ll-rt) the missing URL is not the only violation — err=$err"
row_case "(ll-s) fact row backed by user-answered" '100/min | user-answered | fact' "$OPEN_EMPTY" 1 "kind 'fact' requires provenance"
row_case "(ll-t) open row citing no OR-n" 'parked, owner reporter | deferred | open' "$OR1" 1 "must cite the declared open region"
row_case "(ll-u) open row citing an undeclared OR-n" 'parked under OR-7 | deferred | open' "$OR1" 1 "cites open region 'OR-7', which the Open Regions section does not declare"
row_case "(ll-v) open region with an illegal disposition" "$PARKED" '| OR-1 | Rate limiting policy | figure-it-out-later |' 1 "disposition 'figure-it-out-later' not in"
row_case "(ll-aa) open row backed by user-answered" 'parked under OR-1 | user-answered | open' "$OR1" 1 "kind 'open' requires provenance 'deferred'"
row_case "(ll-ab) Kind outside the closed enum" '100/min | user-answered | guess' "$OPEN_EMPTY" 1 "kind 'guess' not in"
row_case "(ll-x) Open Regions with neither rows nor empty form" "$SETTLED" 'some prose, no table, no empty form.' 1 "Open Regions has no rows and no explicit empty form"
row_case "(ll-pf) a third wording of the Open Regions empty form" "$SETTLED" 'No open regions.' 1 "Open Regions has no rows and no explicit empty form"
row_case "(ll-ac) open-region row of the wrong arity" "$SETTLED" '| OR-1 | Rate limiting policy | pause-and-ask | and one more |' 1 "malformed open-region row"
row_case "(ll-ad) open-region row with an empty Region cell" "$SETTLED" '| OR-1 |  | pause-and-ask |' 1 "OR-1 row has an empty Region cell"
row_case "(ll-ae) duplicated OR-n" "$SETTLED" "$OR1"$'\n| OR-1 | Retry ceiling | reversible-default-and-flag |' 1 "duplicate open-region rows for: OR-1"

# Committed records carry the older empty forms.
receipt_with "$TMP/settled.md" 'No open regions — every decision in scope is ratified.' "$SURFACE_EMPTY" 'No ticket-specific checks — the configured lanes cover this change.' > "$TMP/old-forms.md"
lint --receipt "$TMP/old-forms.md"
expect "(ll-pf) the older Open Regions and Checks empty forms" 0

missing_case() { # missing_case <name> <section title> <its body> <the form that the violation offers>
  receipt_with "$TMP/settled.md" "$OPEN_EMPTY" | grep -vxF -e "## $2" -e "$3" > "$TMP/missing.md"
  lint --receipt "$TMP/missing.md"
  expect "$1" 1 "missing mandated receipt section: $2"
  grep -qF -- "$4" <<< "$err" || fail "$1: the violation does not offer '$4' — err=$err"
}
missing_case "(ll-w) no Open Regions section" 'Open Regions' "$OPEN_EMPTY" "$OPEN_EMPTY"
missing_case "(ll-ah) no Surface Inventory section" 'Surface Inventory' "$SURFACE_EMPTY" "$SURFACE_EMPTY"
missing_case "(ll-ck2) no Checks section" 'Checks' "$CHECKS_EMPTY" "$CHECKS_EMPTY"
missing_case "(ll-fo2) no Fan-out section" 'Fan-out' "$FANOUT_SKIPPED" 'Fan-out: skipped'

# The two modes refuse each other's column count, so they cannot become one parser that takes both.
lint --receipt "$FIX/valid-ledger.md"
expect "(ll-y1) 4-column plan ledger under --receipt" 1 "expected 5 columns"
lint "$FIX/valid-receipt.md"
expect "(ll-y2) 5-column receipt without --receipt" 1 "expected 4 columns"

echo "[ledger-lint-selftest] receipt mode (--receipt): the surface inventory"

# The inventory's cases all share one well-formed ledger, so a failure names a
# surface-row cause and not a provenance-bar one. D-1 and D-2 exist, D-9 does not
# — that asymmetry is what the dangling-citation case rides on.
printf '%s\n' '| D-1 | Rate limit for the import endpoint | 100/min | user-answered | intent |
| D-2 | Empty-list copy | "Nothing imported yet" | user-answered | intent |' > "$TMP/surface-ledger.md"
surface_case() { # surface_case <name> <surface block> <exit code> [violation]
  receipt_with "$TMP/surface-ledger.md" "$OPEN_EMPTY" "$2" > "$TMP/surface.md"
  lint --receipt "$TMP/surface.md"
  expect "$1" "$3" "${4:-}"
}
surface_case "(ll-ag) well-formed surface inventory (both dispositions)" $'| ID | Surface | Disposition |\n| --- | --- | --- |
| S-1 | Loading state for the import list | decided (D-1) |\n| S-2 | Print stylesheet | out-of-scope — nothing here is printed |' 0
surface_case "(ll-ai) Surface Inventory with neither rows nor empty form" 'some prose about the UI, no table, no empty form.' 1 "Surface Inventory has no rows and no explicit empty form"
surface_case "(ll-ak) surface disposition outside the enum" '| S-1 | Loading state | probably fine |' 1 "disposition 'probably fine' not in"
surface_case "(ll-al) 'decided' citing no D-n" '| S-1 | Loading state | decided |' 1 "disposition 'decided' must cite the ledger row"
surface_case "(ll-am) 'decided' citing an undeclared D-n" '| S-1 | Loading state | decided (D-9) |' 1 "S-1 row cites decision 'D-9', which the Decision Ledger does not declare"
surface_case "(ll-an) 'out-of-scope' with no reason" '| S-1 | Print stylesheet | out-of-scope |' 1 "must carry the reason it is out of scope"
surface_case "(ll-ao) a disposition that only starts with a legal token" '| S-1 | Loading state | decidedly unclear (D-1) |' 1 "disposition 'decidedly unclear (D-1)' not in"
surface_case "(ll-ap) surface row with an empty Surface cell" '| S-1 |  | decided (D-1) |' 1 "S-1 row has an empty Surface cell"
surface_case "(ll-aq) surface row of the wrong arity" '| S-1 | Loading state | decided (D-1) | and one more |' 1 "malformed surface row"
surface_case "(ll-ar) duplicated S-n" $'| S-1 | Loading state | decided (D-1) |\n| S-1 | Empty state | decided (D-2) |' 1 "duplicate surface rows for: S-1"

echo "[ledger-lint-selftest] receipt mode: a contract surface states its shape"

# The lint resolves a contract row's cited paths against the repo root it finds from the
# receipt's own directory, so these receipts sit in a real git checkout.
CT_REPO="$TMP/ct-repo"
mkdir -p "$CT_REPO/.claude/pipeline-state" "$CT_REPO/docs" "$TMP/ct-nogit"
git init -q "$CT_REPO"
printf '# API conventions\n\nRoutes are kebab-case.\n' > "$CT_REPO/docs/api-conventions.md"
printf 'outside the repo\n' > "$TMP/outside.md"
CT_SHAPE='Inputs: name (required), tags (optional). Outputs: the created import id. Errors: 409 on a duplicate name.'
ct_lint() { # ct_lint <ledger-rows> <surface-rows> [open-rows] [receipt-dir] — sets rc, err
  local dir="${4:-$CT_REPO/.claude/pipeline-state}"
  printf '%s\n' "$1" > "$TMP/ct-rows.md"
  receipt_with "$TMP/ct-rows.md" "${3:-$OPEN_EMPTY}" "$2" > "$dir/ct.md"
  lint --receipt "$dir/ct.md"
}
ct_ok() { # ct_ok <label> <ledger-rows> <surface-rows>
  ct_lint "$2" "$3"
  expect "(ll-ct) $1" 0
}
ct_bad() { # ct_bad <label> <ledger-rows> <surface-rows> <expected stderr fragment> [open-rows] [receipt-dir]
  ct_lint "$2" "$3" "${5:-}" "${6:-}"
  expect "(ll-ct) $1" 1 "$4"
}

ct_ok 'a contract row citing an intent row with all three labels' \
  "| D-1 | Import create request | POST /imports. $CT_SHAPE | user-answered | intent |" \
  '| S-1 | Import create endpoint | contract (D-1) |'
ct_ok 'a contract row citing a fact row whose convention path exists' \
  "| D-1 | Import route shape | kebab-case. $CT_SHAPE cited (convention): docs/api-conventions.md:3 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |'
ct_ok 'a cited path with no line suffix' \
  "| D-1 | Import route shape | kebab-case. $CT_SHAPE cited (adr): docs/api-conventions.md | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |'
ct_ok "labels that read 'none — <reason>'" \
  '| D-1 | Cache purge script | Inputs: none — it reads no argument. Outputs: none — it writes nothing. Errors: exit 1 when the cache is locked. | user-answered | intent |' \
  '| S-1 | The purge script exit codes | contract (D-1) |'
ct_ok "a 'cited (kb)' pointer, which names no repo path" \
  "| D-1 | Import event payload | $CT_SHAPE cited (kb): <kb-page> | codebase-derived | fact |" \
  '| S-1 | The import.created event | contract (D-1) |'
ct_ok "an unlabeled row cited 'decided', not 'contract'" \
  '| D-1 | Empty-list copy | "Nothing imported yet" | user-answered | intent |' \
  '| S-1 | Empty state for the import list | decided (D-1) |'

ct_bad 'a contract row citing no decision row' \
  "| D-1 | Import create request | $CT_SHAPE | user-answered | intent |" \
  '| S-1 | Import create endpoint | contract |' \
  "disposition 'contract' must cite the ledger row"
for label in Inputs Outputs Errors; do
  case "$label" in
    Inputs) shape='Outputs: the created import id. Errors: 409 on a duplicate name.' ;;
    Outputs) shape='Inputs: name (required), tags (optional). Errors: 409 on a duplicate name.' ;;
    Errors) shape='Inputs: name (required), tags (optional). Outputs: the created import id.' ;;
  esac
  ct_bad "a contract row whose cited row has no '$label:' sentence" \
    "| D-1 | Import create request | POST /imports. $shape | user-answered | intent |" \
    '| S-1 | Import create endpoint | contract (D-1) |' \
    "whose Resolution has no '$label:' sentence"
done
ct_bad "a contract row whose cited row has an empty 'Errors:' label" \
  '| D-1 | Import create request | Inputs: name (required). Outputs: the import id. Errors: | user-answered | intent |' \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  "whose Resolution has no 'Errors:' sentence"
ct_bad 'a contract row citing an open row' \
  '| D-1 | Import create request | parked under OR-1 | deferred | open |' \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'an open row' \
  '| OR-1 | Import request shape | pause-and-ask |'
ct_bad 'a decided row citing an open row under a pause-and-ask region' \
  '| D-1 | Empty-list copy | parked under OR-1 | deferred | open |' \
  '| S-1 | Empty state for the import list | decided (D-1) |' \
  'an open row under pause-and-ask region' \
  '| OR-1 | Empty-list copy | pause-and-ask |'
ct_lint '| D-1 | Empty-list copy | parked under OR-1 | deferred | open |' \
  '| S-1 | Empty state for the import list | decided (D-1) |' \
  '| OR-1 | Empty-list copy | reversible-default-and-flag |'
expect "(ll-ct) a decided row citing an open row under a reversible-default-and-flag region" 0
ct_bad "a cited (convention) path the repo does not have" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): docs/missing-conventions.md:3 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'names a path this repo does not have: docs/missing-conventions.md'
ct_bad "a missing (adr) path beside an existing (convention) one" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): docs/api-conventions.md:3, cited (adr): docs/adr/0009-imports.md:4 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'names a path this repo does not have: docs/adr/0009-imports.md'
ct_bad "a cited path that climbs out of the repo" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): ../outside.md:1 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'names a path outside this repo: ../outside.md'
ct_bad "an absolute cited path, though the file exists" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): $CT_REPO/docs/api-conventions.md:3 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  "names a path outside this repo: $CT_REPO/docs/api-conventions.md"
GIT_CEILING_DIRECTORIES="$TMP" ct_bad "a contract receipt outside any git checkout" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): docs/api-conventions.md:3 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'is not in a git checkout' \
  '' "$TMP/ct-nogit"
# LEDGER_LINT_REPO_ROOT names the tree the cited paths resolve against, in place of the receipt's own checkout
mkdir -p "$TMP/ct-head/docs"
printf 'only the named tree has this\n' > "$TMP/ct-head/docs/head-only.md"
LEDGER_LINT_REPO_ROOT="$TMP/ct-head" ct_ok 'a cited path only the LEDGER_LINT_REPO_ROOT tree has' \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): docs/head-only.md:1 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |'
LEDGER_LINT_REPO_ROOT="$TMP/ct-head" ct_bad "a cited path only the receipt's checkout has, under LEDGER_LINT_REPO_ROOT" \
  "| D-1 | Import route shape | $CT_SHAPE cited (convention): docs/api-conventions.md:3 | codebase-derived | fact |" \
  '| S-1 | Import create endpoint | contract (D-1) |' \
  'names a path this repo does not have: docs/api-conventions.md'

echo "[ledger-lint-selftest] receipt mode: ## Checks"

# The scheduler runs these commands against the pushed head, read from the record's first
# commit — so the lint must read the section the way the scheduler reads it.
ck_lint() { lint --receipt "$1"; }
checks_case() { # checks_case <name> <checks block> <exit code> <violation> [sed expression over the receipt]
  receipt_with "$TMP/settled.md" "$OPEN_EMPTY" "$SURFACE_EMPTY" "$2" | sed "${5:-}" > "$TMP/checks.md"
  ck_lint "$TMP/checks.md"
  expect "$1" "$3" "$4"
}
checks_case "(ll-ck4) neither a command nor the empty form" 'run the usual things.' 1 "Checks has no command and no explicit empty form"
checks_case "(ll-pf) a third wording of the Checks empty form" 'No checks.' 1 "Checks has no command and no explicit empty form"
# The scheduler drops the first three lines and runs the last two, as '--' and 'cmd'.
# shellcheck disable=SC2016  # markdown backticks
for bad in '- run `yarn test` then `yarn lint`' '  - yarn test' '* yarn test' '---' '-echo nospace'; do
  checks_case "(ll-ck5) unreadable check line '$bad'" "$bad" 1 "Checks line is not one command the scheduler can read"
done
checks_case "(ll-ck6a) '#### CHECKS' is the section" "$CHECKS_EMPTY" 0 '' 's/^## Checks$/#### CHECKS/'
checks_case "(ll-ck6b) '## Checks we might add later' is not the section" "$CHECKS_EMPTY" 1 "missing mandated receipt section: Checks" 's/^## Checks$/& we might add later/'
checks_case "(ll-ck6c) a command under the next heading is not a check" $'see below.\n## Notes\n- yarn test' 1 "Checks has no command and no explicit empty form"
checks_case "(ll-ck6d) the first Checks section decides, a second one is not read" $'see below.\n\n## Checks\n- yarn test' 1 "Checks has no command and no explicit empty form"

echo "[ledger-lint-selftest] receipt mode: ## Design frames"

# (ll-df1) a provider repo, frames table with every cell filled → 0, rows counted
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$FIX/valid-receipt-design.md"
[[ "$rc" -eq 0 ]] && grep -q "2 design frame(s)" <<< "$out" \
  && pass "(ll-df1) design.provider set, two filled RS rows → 0" \
  || fail "(ll-df1) valid frames — rc=$rc out=$out err=$err"

# Every design case below starts from that fixture with the section swapped.
grep -v -e '^## Design frames' -e '^| RS' -e '^| --- | --- | --- | --- | --- |' -e '^| RS |' \
  "$FIX/valid-receipt-design.md" > "$TMP/df-none.md"
df_with() { # df_with <heading> <body> — the no-frames receipt plus one design section
  cat "$TMP/df-none.md"; printf '\n%s\n%s\n' "$1" "$2"
}

# (ll-df2) provider set and no section → 1, naming the provider and both forms
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-none.md"
[[ "$rc" -eq 1 ]] && grep -q "config sets design.provider 'figma'" <<< "$err" && grep -q "Design: none — <reason>" <<< "$err" \
  && pass "(ll-df2) design.provider set, no Design frames section → 1, named" \
  || fail "(ll-df2) missing frames — rc=$rc err=$err"

# (ll-df3) ...and WITHOUT a provider the same receipt is clean: the section is optional
ck_lint "$TMP/df-none.md"
[[ "$rc" -eq 0 ]] \
  && pass "(ll-df3) no design.provider, no Design frames section → 0" \
  || fail "(ll-df3) section required without a provider — rc=$rc err=$err"

# (ll-df4) the section with neither a row nor a disarm → 1
df_with '## Design frames' 'The screens are in Figma.' > "$TMP/df-prose.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-prose.md"
[[ "$rc" -eq 1 ]] && grep -q "config sets design.provider" <<< "$err" \
  && pass "(ll-df4) Design frames with neither an RS row nor a disarm → 1" \
  || fail "(ll-df4) prose-only frames — rc=$rc err=$err"

# (ll-df5) a disarm with no reason → 1; with one → 0
df_with '## Design frames' 'Design: none' > "$TMP/df-bare.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-bare.md"
[[ "$rc" -eq 1 ]] && grep -q "disarms this ticket but states no reason" <<< "$err" \
  && pass "(ll-df5a) 'Design: none' with no reason → 1, named" \
  || fail "(ll-df5a) bare disarm — rc=$rc err=$err"
df_with '## Design frames' 'Design: none — this ticket renders no new screen' > "$TMP/df-disarm.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-disarm.md"
[[ "$rc" -eq 0 ]] \
  && pass "(ll-df5b) 'Design: none — <reason>' → 0" \
  || fail "(ll-df5b) reasoned disarm — rc=$rc err=$err"
# (ll-df5c) a dash with nothing after it is not a reason
for bare in 'Design: none —' 'Design: none - ' 'Design: none --'; do
  df_with '## Design frames' "$bare" > "$TMP/df-dash.md"
  SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-dash.md"
  [[ "$rc" -eq 1 ]] && grep -q "disarms this ticket but states no reason" <<< "$err" \
    && pass "(ll-df5c) '$bare' (a dash, no reason) → 1, named" \
    || fail "(ll-df5c) dash-only disarm '$bare' — rc=$rc err=$err"
done

# (ll-df6) a row with an empty must-show cell → 1: it is the record's only per-row assertion.
# Driven on a repo WITHOUT a provider too — the smoke reads rows wherever they are.
df_with '## Design frames' '| RS | route | state | frame | must-show |
| --- | --- | --- | --- | --- |
| RS-1 | /imports | empty | 815:2201 |  |' > "$TMP/df-nomust.md"
for cfg in config-design config-no-design; do
  SECOND_SHIFT_CONFIG="$TMP/$cfg.json" ck_lint "$TMP/df-nomust.md"
  [[ "$rc" -eq 1 ]] && grep -q "RS-1 row has an empty must-show cell" <<< "$err" \
    && pass "(ll-df6) RS row with an empty must-show cell ($cfg) → 1, named" \
    || fail "(ll-df6) empty must-show ($cfg) — rc=$rc err=$err"
done

# (ll-df7) the gate's 4-column RS row (AC refs, no frame, no must-show) → 1, not read as armed
df_with '## Design frames' '| RS-1 | /imports | empty | AC-1 |' > "$TMP/df-4col.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-4col.md"
[[ "$rc" -eq 1 ]] && grep -q "malformed design frames row" <<< "$err" \
  && pass "(ll-df7) a 4-column RS row → 1, named" \
  || fail "(ll-df7) 4-column row — rc=$rc err=$err"

# (ll-df7b) an escaped pipe in a cell → 1: the scheduler splits on it, so its cells differ
df_with '## Design frames' '| RS-1 | /imports | empty | 815:2201 | a \| b |' > "$TMP/df-esc.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-esc.md"
[[ "$rc" -eq 1 ]] && grep -q "escaped pipe" <<< "$err" \
  && pass "(ll-df7b) an RS row with an escaped pipe → 1, named" \
  || fail "(ll-df7b) escaped pipe — rc=$rc err=$err"

# (ll-df7c) a figma.com node URL in the frame cell, a branch URL with more query parameters, and a bare id → 0
df_with '## Design frames' '| RS | route | state | frame | must-show |
| --- | --- | --- | --- | --- |
| RS-1 | /imports | empty | https://www.figma.com/design/AbC123/Imports?node-id=815-2201 | Nothing imported yet |
| RS-2 | /imports | loaded | https://www.figma.com/design/AbC123/branch/XyZ789/Imports?node-id=815-2240&t=k2&m=dev | data-test=import-row |
| RS-3 | /imports | error | 815:2260 | Import failed |' > "$TMP/df-url.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-url.md"
[[ "$rc" -eq 0 ]] && grep -q "3 design frame(s)" <<< "$out" \
  && pass "(ll-df7c) frame cells holding a node URL, a branch URL and a bare id → 0" \
  || fail "(ll-df7c) URL frame cells — rc=$rc out=$out err=$err"

# (ll-df8) '## Design' is the section too, as the gate accepted it; '## Design notes' is not
df_with '### design' '| RS-1 | /imports | empty | 815:2201 | Nothing imported yet |' > "$TMP/df-short.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-short.md"
[[ "$rc" -eq 0 ]] && grep -q "1 design frame(s)" <<< "$out" \
  && pass "(ll-df8a) '### design' carries the frames → 0" \
  || fail "(ll-df8a) short title — rc=$rc err=$err"
df_with '## Design notes' '| RS-1 | /imports | empty | 815:2201 | Nothing imported yet |' > "$TMP/df-notes.md"
SECOND_SHIFT_CONFIG="$TMP/config-design.json" ck_lint "$TMP/df-notes.md"
[[ "$rc" -eq 1 ]] && grep -q "config sets design.provider" <<< "$err" \
  && pass "(ll-df8b) '## Design notes' is not the section → 1" \
  || fail "(ll-df8b) longer title — rc=$rc err=$err"

# (ll-df9) with SECOND_SHIFT_CONFIG unset, the config is the one in the receipt's own checkout
# (<repo>/.claude/second-shift.config.json), as the scheduler reads it.
mkdir -p "$TMP/repo/.claude/pipeline-state"
git -C "$TMP/repo" init -q
cp "$TMP/config-design.json" "$TMP/repo/.claude/second-shift.config.json"
cp "$TMP/df-none.md" "$TMP/repo/.claude/pipeline-state/1-ledger.md"
rc=$(env -u SECOND_SHIFT_CONFIG bash "$LINT" --receipt "$TMP/repo/.claude/pipeline-state/1-ledger.md" >/dev/null 2>&1; echo $?)
rc2=$(env -u SECOND_SHIFT_CONFIG bash "$LINT" --receipt "$TMP/df-none.md" >/dev/null 2>&1; echo $?)
[[ "$rc" -eq 1 && "$rc2" -eq 0 ]] \
  && pass "(ll-df9) no SECOND_SHIFT_CONFIG: the receipt's checkout config arms the rule; outside a checkout nothing does" \
  || fail "(ll-df9) config fallback — in-repo rc=$rc, no-repo rc=$rc2"

# (ll-df10) a config that is present but not JSON → 2, never a silent 'no provider'
printf '{not json\n' > "$TMP/config-broken.json"
SECOND_SHIFT_CONFIG="$TMP/config-broken.json" ck_lint "$TMP/df-none.md"
expect "(ll-df10) unparseable config" 2

echo "[ledger-lint-selftest] receipt mode: ## Design frames, the saved screens of a Claude Design artifact"

printf '{"design":{"provider":"claude-design"}}\n' > "$TMP/config-claude-design.json"
CD_HASH="$(printf 'ab%.0s' {1..32})"
CD_SOURCE='Design source: https://claude.ai/artifact/a1B2-c3 version 7'
CD_ROW='| RS-1 | /imports | empty | project/ImportsEmpty.dc.html | Nothing imported yet |'
CD_SAVED="- \`project/ImportsEmpty.dc.html\` sha256 $CD_HASH"
CD_CANVAS="- \`project/canvas.json\` sha256 $CD_HASH"
CD_COMMITTED=('| RS-1 | /imports | empty | docs/design/imports.html | Nothing imported yet |' '| RS-2 | /imports | loaded | docs/design/Imports loaded.png | data-test=import-row |')
CD_V=8
cd_lint() { # cd_lint <config name> <section line>... — lints a v$CD_V receipt with those lines as its design section
  local cfg="$1"; shift
  { sed "s/^Receipt: v7\$/Receipt: v$CD_V/" "$FIX/valid-receipt-v7.md"; printf '\n## Design frames\n\n'; printf '%s\n' "$@"; } > "$TMP/cd.md"
  SECOND_SHIFT_CONFIG="$TMP/$cfg.json" ck_lint "$TMP/cd.md"
}
cd_ok() { # cd_ok <label> <config name> <section line>...
  local label="$1"; shift
  cd_lint "$@"
  [[ "$rc" -eq 0 ]] && pass "$label → 0" || fail "$label — rc=$rc err=$err"
}
cd_bad() { # cd_bad <label> <expected violation> <config name> <section line>... — exactly that one violation
  local label="$1" want="$2"; shift 2
  cd_lint "$@"
  [[ "$rc" -eq 1 ]] && grep -qF -- "$want" <<< "$err" && grep -q 'FAIL — 1 violation(s)' <<< "$err" \
    && pass "$label → 1, named" || fail "$label — rc=$rc err=$err"
}

# (ll-cd1) a complete section, and the forms it may take
cd_ok "(ll-cd1) claude-design: source, row and saved files" config-claude-design "$CD_SOURCE" '' "$CD_ROW" '' "$CD_SAVED" "$CD_CANVAS"
grep -q '1 design frame(s)' <<< "$out" || fail "(ll-cd1) the frame count is missing — out=$out"
cd_ok "(ll-cd1) claude-design: a claude.ai/code/artifact link" config-claude-design "${CD_SOURCE/claude.ai\/artifact/claude.ai/code/artifact}" "$CD_ROW" "$CD_SAVED"
cd_ok "(ll-cd1) claude-design: a file name with a space" config-claude-design "$CD_SOURCE" "${CD_ROW/ImportsEmpty/Imports Empty}" "${CD_SAVED/ImportsEmpty/Imports Empty}"
cd_ok "(ll-cd1) claude-design: a disarm needs no source and no files" config-claude-design 'Design: none — the design could not be read: the artifact tools do not serve it to this account'
cd_ok "(ll-cd1) claude-design: CRLF line ends" config-claude-design "$CD_SOURCE"$'\r' "$CD_ROW"$'\r' "$CD_SAVED"$'\r'

# (ll-cd2) the source line is optional, and it is not checked
cd_ok "(ll-cd2) claude-design: no source line beside a saved file" config-claude-design "$CD_ROW" "$CD_SAVED"
cd_ok "(ll-cd2) claude-design: a source line with no version" config-claude-design "${CD_SOURCE% version 7}" "$CD_ROW" "$CD_SAVED"

# (ll-cd3) the frame cell can name a committed file, in a receipt of before the saved screens and in the newest
for CD_V in 7 8; do
  cd_ok "(ll-cd3) claude-design, v$CD_V: an HTML and a PNG frame, with no source line and no saved-file line" config-claude-design "${CD_COMMITTED[@]}"
  grep -q '2 design frame(s)' <<< "$out" || fail "(ll-cd3) v$CD_V: the frame count is missing — out=$out"
done
cd_ok "(ll-cd3) claude-design: a saved screen beside a committed frame" config-claude-design "$CD_SOURCE" "$CD_ROW" "${CD_COMMITTED[1]}" "$CD_SAVED"

# (ll-cd4) the saved-file lines
for hash in "${CD_HASH%?}" "${CD_HASH}a" "${CD_HASH/a/g}" '<64 hex>' ''; do
  cd_bad "(ll-cd4) claude-design: the hash is '$hash'" 'saved-file line is malformed' config-claude-design "$CD_SOURCE" "$CD_ROW" "$CD_SAVED" "- \`project/canvas.json\` sha256 $hash"
done
for bullet in "- project/canvas.json sha256 $CD_HASH" "* \`project/canvas.json\` sha256 $CD_HASH" "  $CD_CANVAS" "- sha256 $CD_HASH of project/canvas.json" "-\`project/canvas.json\` sha256 $CD_HASH" \
  "- \`project/canvas.json\` $CD_HASH" "- \`project/canvas.json\` md5 $CD_HASH" "- \`project/canvas.json\` ${CD_HASH:0:12}" "- \`project/canvas.json\`" "- \`canvas.json\` sha256 ${CD_HASH:0:12}" "- canvas.json $CD_HASH"; do
  cd_bad "(ll-cd4) claude-design: the bullet '${bullet:0:36}'" 'saved-file line is malformed' config-claude-design "$CD_SOURCE" "$CD_ROW" "$CD_SAVED" "$bullet"
done
for path in project/../canvas.json ../project/canvas.json /project/canvas.json ../canvas.json /etc/hosts canvas.json project/ projects/canvas.json _components/Row.dc.html; do
  cd_bad "(ll-cd4) claude-design: the saved path is $path" "leaves 'project/'" config-claude-design "$CD_SOURCE" "$CD_ROW" "$CD_SAVED" "- \`$path\` sha256 $CD_HASH"
done
cd_bad "(ll-cd4) claude-design: one file on two lines" "'project/canvas.json' has more than one saved-file line" config-claude-design "$CD_SOURCE" "$CD_ROW" "$CD_SAVED" "$CD_CANVAS" "$CD_CANVAS"
for bullet in '- the empty state is the first board' "- \`project/canvas.json\` holds the board order" "- the approved pictures are from commit ${CD_HASH:0:40}" '- the frames are committed, so they have no sha256 line' "- \`docs/design/imports.html\` is the approved screen"; do
  cd_ok "(ll-cd4) claude-design: the prose bullet '${bullet:0:36}'" config-claude-design "$CD_ROW" "$CD_SAVED" "$bullet"
done

# (ll-cd5) under figma the build would open such rows with the Figma tools, so the lines are refused, with rows or without
FIG_ROW='| RS-1 | /imports | empty | 815:2201 | Nothing imported yet |'
cd_bad "(ll-cd5) figma: a source line" "is for design.provider 'claude-design': $CD_SOURCE" config-design "$CD_SOURCE" "$FIG_ROW"
cd_bad "(ll-cd5) figma: a saved-file line" "is for design.provider 'claude-design': $CD_CANVAS" config-design "$FIG_ROW" "$CD_CANVAS"
cd_bad "(ll-cd5) figma: a source line beside a disarm" "is for design.provider 'claude-design': $CD_SOURCE" config-design 'Design: none — a wording change' "$CD_SOURCE"
cd_ok "(ll-cd5) figma: another bullet" config-design "$FIG_ROW" '- the project/ board holds the empty state'

# (ll-cd6) with no provider neither rule applies
cd_ok "(ll-cd6) no provider: a source line and a malformed bullet" config-no-design "$CD_SOURCE" "$FIG_ROW" "- \`project/canvas.json\` sha256 none"

# (ll-cd7) LEDGER_LINT_REPO_ROOT marks the committed record of a pushed head, whose build cannot save a screen again
CD_BAD_LINE="- \`project/canvas.json\` sha256 none"
LEDGER_LINT_REPO_ROOT="$TMP" cd_ok "(ll-cd7) claude-design: a committed record with a malformed saved-file line" config-claude-design "$CD_ROW" "$CD_BAD_LINE"
LEDGER_LINT_REPO_ROOT="$TMP" cd_ok "(ll-cd7) figma: a committed record with a source line" config-design 'Design source: https://www.figma.com/design/AbC123/Imports' "$FIG_ROW"
LEDGER_LINT_REPO_ROOT="$TMP" cd_bad "(ll-cd7) claude-design: a committed record still owes its frame cell" 'RS-1 row has an empty frame cell' config-claude-design "${CD_ROW/project\/ImportsEmpty.dc.html/}"

# (ll-cd8) below v8 a line that an earlier lint accepted is not refused; the rows are checked as before
CD_V=7
cd_ok "(ll-cd8) claude-design, v7: a bare frame name, a prose bullet and a malformed saved-file line" config-claude-design "${CD_ROW/project\/ImportsEmpty.dc.html/detail}" '- the empty state is the first board' "$CD_BAD_LINE"
cd_ok "(ll-cd8) figma, v7: a source line and a saved-file line" config-design 'Design source: https://www.figma.com/design/AbC123/Imports' "$FIG_ROW" "$CD_CANVAS"
cd_bad "(ll-cd8) claude-design, v7: an empty frame cell" 'RS-1 row has an empty frame cell' config-claude-design "${CD_ROW/project\/ImportsEmpty.dc.html/}"

echo "[ledger-lint-selftest] receipt mode: ## Fan-out"

# What the intake fan-out achieved over plain intake, per ticket. Each case breaks one rule
# of the section and leaves the rest of the receipt legal, so its failure names one cause.
FO_OK=$'Refuter: cross (opus/fable alternating)\nLenses: retry-semantics opus 1/3 · premortem fable 0/2\nTally: rows added 1 · snapshot claims overturned 0 · questions added 0\n\n| ID | Angle | Claim | Tag | Disposition |\n| --- | --- | --- | --- | --- |\n| F-1 | retry-semantics | The worker retries a 409 forever | new | became D-1 |\n\n### Snapshot\n\n    | D-1 | Rate limit | 100/min |'
fo_lint() { # fo_lint <fanout-block> — sets rc, out, err
  receipt_with "$TMP/settled.md" "$OPEN_EMPTY" "$SURFACE_EMPTY" "$CHECKS_EMPTY" "$1" > "$TMP/fo.md"
  ck_lint "$TMP/fo.md"
}

# (ll-fo3) a reasoned skip or failure is the whole section → 0; a bare one → 1
fo_lint 'Fan-out: failed — exceeded 30 min'
rc_ok=$rc
fo_lint 'Fan-out: skipped'
[[ "$rc_ok" -eq 0 && "$rc" -eq 1 ]] && grep -q "without saying who or what" <<< "$err" \
  && pass "(ll-fo3) 'failed — <what>' → 0; a bare 'skipped' → 1, named" \
  || fail "(ll-fo3) explicit forms — reasoned rc=$rc_ok bare rc=$rc err=$err"

# (ll-fo3b) only the operator skips the fan-out. The operator's form, in any case and
# at a word end, → 0; the skip lines stages and fixtures used to write → 1, under their own
# violation, never the bare-skip one.
for ok_line in \
  'Fan-out: skipped — by the operator at the intake notice: no reason given' \
  'Fan-out: skipped — by the operator; a design-only ticket' \
  "Fan-out: skipped — By The Operator's call at the notice" \
  'Fan-out: skipped by the operator'; do
  fo_lint "$ok_line"
  [[ "$rc" -eq 0 ]] \
    && pass "(ll-fo3b) operator skip → 0: $ok_line" \
    || fail "(ll-fo3b) operator skip — rc=$rc err=$err line=$ok_line"
done
for bad_line in \
  'Fan-out: skipped — by intake-orchestrator; the fan-out runs only in /plan-interview pre-flight' \
  'Fan-out: skipped — by intake-interviewer; the fan-out runs only in /plan-interview pre-flight' \
  'Fan-out: skipped — by the selftest fixture, which runs no intake' \
  'Fan-out: skipped — by the operations team' \
  'Fan-out: skipped — budget, not by the operator'; do
  fo_lint "$bad_line"
  [[ "$rc" -eq 1 ]] && grep -q "Fan-out skip does not name the operator" <<< "$err" && ! grep -q "without saying who or what" <<< "$err" \
    && pass "(ll-fo3b) non-operator skip → 1, under its own violation: $bad_line" \
    || fail "(ll-fo3b) non-operator skip — rc=$rc err=$err line=$bad_line"
done

# (ll-fo4) the disposed form with every part → 0 (the discriminator for fo5–fo9)
fo_lint "$FO_OK"
[[ "$rc" -eq 0 ]] && grep -q "1 fan-out item(s)" <<< "$out" \
  && pass "(ll-fo4) minimal disposed form → 0" \
  || fail "(ll-fo4) minimal disposed form — rc=$rc err=$err"

# (ll-fo5) each mandated part removed in turn → 1, naming that part
for part in 'Tally:' 'Refuter:' 'Lenses:' '### Snapshot'; do
  fo_lint "$(grep -vF "$part" <<< "$FO_OK" | grep -v '^    ')"
  [[ "$rc" -eq 1 ]] && grep -qF "${part#\#\#\# }" <<< "$err" \
    && pass "(ll-fo5) disposed form without '$part' → 1, named" \
    || fail "(ll-fo5) without '$part' — rc=$rc err=$err"
done

# (ll-fo6) a tag outside the enum, and an 'overturned' that names no claim → 1 each
fo_lint "${FO_OK/| new |/| novel |}"
rc_enum=$rc; err_enum=$err
fo_lint "${FO_OK/| new |/| overturned |}"
[[ "$rc_enum" -eq 1 && "$rc" -eq 1 ]] && grep -q "not in {new" <<< "$err_enum" && grep -q "must name the snapshot claim" <<< "$err" \
  && pass "(ll-fo6) unknown tag → 1; bare 'overturned' → 1, both named" \
  || fail "(ll-fo6) tags — enum rc=$rc_enum overturned rc=$rc err=$err_enum / $err"

# (ll-fo7) a disposition citing a D-n the ledger never declares → 1
fo_lint "${FO_OK/became D-1/became D-9}"
[[ "$rc" -eq 1 ]] && grep -q "cites decision 'D-9'" <<< "$err" \
  && pass "(ll-fo7) disposition cites an undeclared D-9 → 1" \
  || fail "(ll-fo7) dangling disposition — rc=$rc err=$err"

# (ll-fo8) no F rows: 1 without the empty-pool line, 0 with it
FO_EMPTY=$(grep -v -e '^| F-1' -e '^| ID' -e '^| ---' <<< "$FO_OK")
fo_lint "$FO_EMPTY"
rc_no=$rc
# The empty-pool line belongs in the section body, above '### Snapshot' (which closes it).
fo_lint "${FO_EMPTY/Tally:/Pool: empty — no claim survived refutation.$'\n'Tally:}"
[[ "$rc_no" -eq 1 && "$rc" -eq 0 ]] \
  && pass "(ll-fo8) no rows → 1; with the empty-pool line → 0" \
  || fail "(ll-fo8) empty pool — without rc=$rc_no with rc=$rc"

# (ll-fo9) a snapshot pasted unindented → 1, naming the indentation rule
fo_lint "${FO_OK/    | D-1 | Rate limit | 100\/min |/| D-7 | Rate limit | 100\/min | user-answered | intent |}"
[[ "$rc" -eq 1 ]] && grep -q "indent the snapshot four spaces" <<< "$err" \
  && pass "(ll-fo9) unindented snapshot rows → 1, named" \
  || fail "(ll-fo9) unindented snapshot — rc=$rc err=$err"

# (ll-fo10) each row-level rule broken in turn → 1, naming it: a blank Claim, a blank
# Disposition, a 3-column row, and a tag that only starts with an enum word
fo_row_case() { # fo_row_case <label> <replacement F-1 row> <expected stderr fragment>
  fo_lint "${FO_OK/| F-1 | retry-semantics | The worker retries a 409 forever | new | became D-1 |/$2}"
  [[ "$rc" -eq 1 ]] && grep -qF "$3" <<< "$err" \
    && pass "(ll-fo10) $1 → 1, named" \
    || fail "(ll-fo10) $1 — rc=$rc err=$err"
}
fo_row_case 'blank Angle' '| F-1 |  | The worker retries a 409 forever | new | became D-1 |' 'empty Angle cell'
fo_row_case 'blank Claim' '| F-1 | retry-semantics |  | new | became D-1 |' 'empty Claim cell'
fo_row_case 'blank Disposition' '| F-1 | retry-semantics | The worker retries a 409 forever | new |  |' 'empty Disposition cell'
fo_row_case '4-column row (no Angle)' '| F-1 | The worker retries a 409 forever | new | became D-1 |' 'malformed fan-out row'
fo_row_case "tag 'newer'" '| F-1 | retry-semantics | The worker retries a 409 forever | newer | became D-1 |' "tag 'newer' not in"

# (ll-fo11) a '### Snapshot' that sits under another section does not count → 1
fo_lint "$(grep -vF '### Snapshot' <<< "$FO_OK" | grep -v '^    ')"
printf '\n## Notes\n\n### Snapshot\n\n    | D-1 | Rate limit | 100/min |\n' >> "$TMP/fo.md"
ck_lint "$TMP/fo.md"
[[ "$rc" -eq 1 ]] && grep -qF "no '### Snapshot' subsection" <<< "$err" \
  && pass "(ll-fo11) a Snapshot outside the Fan-out section → 1, named" \
  || fail "(ll-fo11) misplaced snapshot — rc=$rc err=$err"

echo "[ledger-lint-selftest] receipt mode: ## Fan-out, the v5 form"

# Each case is the v5 fixture with one thing changed, so its failure names one cause. The fixture's
# rows: the retry row and the 409 row both came from F-1, the validation row from F-3, the upload-size
# row is what F-2 already had. The mutations reach the rows by their text, and an expected violation
# is an extended regex.
V5="$FIX/valid-receipt-v5.md"
VCUR_V4="$FIX/valid-receipt.md"
f5_case() { # f5_case <label> <receipt> <expected rc> [expected stderr regex]
  ck_lint "$2"
  [[ "$rc" -eq "$3" ]] && { [[ -z "${4:-}" ]] || grep -qE -- "$4" <<< "$err"; } \
    && pass "(ll-f5) $1 → $3${4:+, named}" \
    || fail "(ll-f5) $1 — rc=$rc err=$err"
}
f5_sed() { # f5_sed <label> <sed expression> <expected rc> [expected stderr regex]
  sed "$2" "$V5" > "$TMP/f5.md"
  f5_case "$1" "$TMP/f5.md" "$3" "${4:-}"
}

# (ll-f5a) the fixture: no Refuter line, one finding that became two rows, linked rows, a tally that
# agrees, two questions listed → 0, read as v5
ck_lint "$V5"
[[ "$rc" -eq 0 ]] && grep -q "receipt v5" <<< "$out" && grep -q "4 fan-out item(s)" <<< "$out" && ! grep -q '^Refuter:' "$V5" \
  && pass "(ll-f5a) v5 receipt with no 'Refuter:' line, linked rows and an agreeing tally → 0" \
  || fail "(ll-f5a) v5 fixture — rc=$rc out=$out err=$err"

# (ll-f5b) a 'became' row with no From: naming the finding → 1
f5_sed "the rows F-1 became carry no From:" 's/ From: F-1 |/ |/' 1 "disposition 'became D-[0-9]+', but the Resolution of D-[0-9]+ has no 'From: F-1'"
f5_sed "the rows F-1 became name F-3 instead" 's/ From: F-1 |/ From: F-3 |/' 1 "disposition 'became D-[0-9]+', but the Resolution of D-[0-9]+ has no 'From: F-1'"

# (ll-f5c) a From: that names a finding the table does not declare → 1
f5_sed "the 409 row also names F-9" 's/409\. From: F-1 |/409. From: F-1, F-9 |/' 1 "row: 'From: F-9' names a finding the Fan-out table does not declare"

# (ll-f5d) a From: on a row the finding's disposition does not name → 1
f5_sed "the 409 row also names F-2, an already-had finding" 's/409\. From: F-1 |/409. From: F-1, F-2 |/' 1 "row: 'From: F-2', but finding F-2's disposition does not say 'became D-[0-9]+'"
f5_sed "the retry row also names F-3" 's/status\. From: F-1 |/status. From: F-1, F-3 |/' 1 "row: 'From: F-3', but finding F-3's disposition does not say 'became D-[0-9]+'"

# (ll-f5e) the From: may sit anywhere in the cell, a departure sentence after it → 0
f5_sed "a From: before a departure sentence" 's/ From: F-1 |/ From: F-1. Changed in build: the retry stays off. |/' 0

# (ll-f5f) each tally count that disagrees with the rows → 1, named
f5_sed "'rows added' one over the rows" 's/rows added 3/rows added 4/' 1 "Tally says 'rows added 4', but 3 distinct D-n follow 'became'"
f5_sed "an already-had finding that became its row, counted as added" \
  's/rows added 3/rows added 4/; s/| already had — \(.*\) |$/| became \1 |/; s/the operator.s comment https/the comment From: F-2 https/' \
  1 "Tally says 'rows added 4', but 3 distinct D-n follow 'became'"
f5_sed "'snapshot claims overturned' under the overturned rows" 's/snapshot claims overturned 1/snapshot claims overturned 0/' 1 "Tally says 'snapshot claims overturned 0', but 1 row\(s\) are tagged 'overturned'"
f5_sed "'questions added' over the ids it lists" 's/questions added 2 (/questions added 3 (/' 1 "Tally says 'questions added 3' but lists 2 id\(s\)"
f5_sed "'questions added' with no id list" 's/questions added 2 ([^)]*)/questions added 2/' 1 "Tally says 'questions added 2' but lists 0 id\(s\)"
f5_sed "the zero form 'questions added 0'" 's/questions added 2 ([^)]*)/questions added 0/' 0
f5_sed "a tally with no 'rows added'" 's/rows added 3 · //' 1 "Tally has no 'rows added <n>'"
grep -vF '409. From: F-1' "$V5" > "$TMP/f5-undeclared.md"
f5_case "'questions added' lists a row the ledger does not declare" "$TMP/f5-undeclared.md" 1 "Tally 'questions added' lists D-[0-9]+, which the Decision Ledger does not declare"
f5_sed "'questions added' lists a row no 'became' names" 's/became \(D-[0-9]*\), D-[0-9]* |/became \1 |/' 1 "Tally 'questions added' lists D-[0-9]+, which no Fan-out disposition names after 'became'"

# (ll-f5g) the v5 empty pool: the new line → 0; the line below v5 → 1, naming the v5 line
awk '/^\| F-[0-9]|^\| ID \| Angle|^\| --- \| --- \| --- \| --- \| --- \|$/ {next}
  /^Tally:/ {print "Pool: empty — no lens made a claim."; print "Tally: rows added 0 · snapshot claims overturned 0 · questions added 0"; next}
  {sub(/ From: F-[0-9]+ \|/, " |"); print}' "$V5" > "$TMP/f5-empty.md"
f5_case "no F rows and 'Pool: empty — no lens made a claim.'" "$TMP/f5-empty.md" 0
sed 's/^Pool: empty — no lens made a claim\.$/Pool: empty — no claim survived refutation./' "$TMP/f5-empty.md" > "$TMP/f5-empty-old.md"
f5_case "no F rows and the empty-pool line below v5" "$TMP/f5-empty-old.md" 1 "no empty-pool line \('Pool: empty — no lens made a claim\.'\)"

# (ll-f5h) a skipped fan-out declares no finding, so a From: on a v5 row names an undeclared one
awk '/^## Fan-out/ {print; print ""; print "Fan-out: skipped — by the operator, during the run: no reason given"; skip = 1; next} skip && /^## / {skip = 0} !skip' "$V5" > "$TMP/f5-skipped.md"
f5_case "a skipped fan-out and a row with 'From: F-1'" "$TMP/f5-skipped.md" 1 "row: 'From: F-1' names a finding the Fan-out table does not declare"
sed 's/ From: F-[0-9]* |/ |/' "$TMP/f5-skipped.md" > "$TMP/f5-skipped-clean.md"
f5_case "a skipped fan-out during the run, no From:" "$TMP/f5-skipped-clean.md" 0

# (ll-f5i) below v5 nothing changes: the v4 fixture still needs its Refuter line and keeps the old
# empty-pool line; its unlinked 'became' rows and its unlisted tally lint clean in (ll-o)
grep -v '^Refuter:' "$VCUR_V4" > "$TMP/f5-v4-norefuter.md"
f5_case "the v4 fixture without its 'Refuter:' line" "$TMP/f5-v4-norefuter.md" 1 "Fan-out has no 'Refuter:' line"
awk '/^\| F-[0-9]|^\| ID \| Angle|^\| --- \| --- \| --- \| --- \| --- \|$/ {next} {print} /^Tally:/ {print "Pool: empty — no claim survived refutation."}' "$VCUR_V4" > "$TMP/f5-v4-empty.md"
f5_case "the v4 fixture with no F rows and the old empty-pool line" "$TMP/f5-v4-empty.md" 0

echo "[ledger-lint-selftest] receipt mode: codebase-derived evidence"

# A receipt's codebase-derived row states the command it ran or why the fact is only cited.
# Each case is a one-row receipt whose only variable is that row's Resolution cell.
ev_lint() { # ev_lint <resolution-cell> — sets rc, out, err
  printf '| D-1 | DTO validation library | %s | codebase-derived | fact |\n' "$1" > "$TMP/ev-row.md"
  receipt_with "$TMP/ev-row.md" "$OPEN_EMPTY" > "$TMP/ev.md"
  ck_lint "$TMP/ev.md"
}

# (ll-ev1) the green forms → 0 each
ev_ok() { # ev_ok <label> <resolution-cell>
  ev_lint "$2"
  expect "(ll-ev1) $1" 0
}
# shellcheck disable=SC2016
{
ev_ok 'a run: row' 'run: `grep -rl class-validator src` → 41'
ev_ok "a '->' arrow" 'class-validator — run: `grep -rl class-validator src` -> 41'
ev_ok "'Run:' in another case" 'class-validator — Run: `grep -rl class-validator src` → 41'
ev_ok 'a double-backtick command' 'class-validator — run: ``grep -c "`" docs/a.md`` → 12'
ev_ok 'an escaped pipe in the command' 'class-validator — run: `grep -rl class-validator src \| wc -l` → 41'
ev_ok "a 'cited (convention):' row" 'class-validator — CITED (convention): CLAUDE.md:14'
}

# (ll-ev2) each refusal → 1, naming its own cause
ev_bad() { # ev_bad <label> <resolution-cell> <expected stderr fragment>
  ev_lint "$2"
  expect "(ll-ev2) $1" 1 "$3"
}
# shellcheck disable=SC2016
{
ev_bad 'an unmarked row (a bare citation)' 'class-validator (repo convention, CLAUDE.md:14)' 'states its evidence in the Resolution cell'
ev_bad "'run:' as a substring of another word" 'class-validator — rerun: `grep -rl x src` → 41' 'states its evidence in the Resolution cell'
ev_bad "a blank 'run:' command" 'class-validator — run: `  ` → 41' "'run:' needs a non-empty command"
ev_bad "a 'run:' command outside a code span" 'class-validator — run: grep -rl x src → 41' "'run:' needs a non-empty command"
ev_bad "an empty 'run:' output" 'class-validator — run: `grep -rl x src` →' "'run:' needs the decisive output"
ev_bad "a 'run:' with no arrow" 'class-validator — run: `grep -rl x src` 41' "'run:' needs the decisive output"
ev_bad "'cited:' with no reason" 'class-validator — cited: CLAUDE.md:14' "'cited' names no reason"
ev_bad "a reason outside the enum (knowledge-base)" 'audit rows are retained — cited (knowledge-base): <kb-page>' "cited reason 'knowledge-base' not in {convention | adr | kb}"
ev_bad "'cited (adr):' with no source" 'deletedAt timestamp — cited (adr):' 'names no source after the colon (a path:line)'
ev_bad "'cited (kb):' with no page" 'audit rows are retained — cited (kb):' "names no source after the colon (the page, copied from the answer's Sources: list)"
}

# (ll-ev3) the violation text shows the author's '\|', never the parser's internal placeholder
ev_lint 'grep -rl x src \| wc -l gives 41 (CLAUDE.md:14)'
[[ "$rc" -eq 1 ]] && grep -qF 'src \| wc -l' <<< "$err" && ! grep -q 'LEDGER_LINT_PIPE' <<< "$err" \
  && pass "(ll-ev3) an escaped pipe in the cell is shown as '\\|' in the violation" \
  || fail "(ll-ev3) pipe placeholder leaked — rc=$rc err=$err"

# (ll-ev4) the rule is receipt-mode and codebase-derived only. An unmarked codebase-derived row in
# a 4-column in-plan ledger lints clean (exitplan-ledger-gate.sh runs the default mode), and so
# does a receipt's ticket-sourced row, which cites its comment by URL instead.
plan_case "(ll-ev4) unmarked codebase-derived row in an in-plan ledger, default mode" 0 '' \
  '| D-1 | DTO validation library | class-validator (repo convention, CLAUDE.md:14) | codebase-derived |'
printf '%s\n' '| D-1 | Max upload size | 50 MB, per https://example.invalid/tracker/PROJ-9999#comment-7 | ticket-sourced | fact |' > "$TMP/ev-row.md"
receipt_with "$TMP/ev-row.md" "$OPEN_EMPTY" > "$TMP/ev-ticket.md"
ck_lint "$TMP/ev-ticket.md"
[[ "$rc" -eq 0 ]] \
  && pass "(ll-ev4) a receipt's ticket-sourced row with its URL and no evidence form → 0" \
  || fail "(ll-ev4) ticket-sourced row asked for evidence — rc=$rc err=$err"

echo "[ledger-lint-selftest] receipt mode: the version line and ## Intake steps"

# Each case is the v4 fixture with one thing changed, so its failure
# names one cause.
VCUR="$FIX/valid-receipt.md"
rv_case() { # rv_case <label> <receipt> <expected rc> [expected stderr fragment]
  ck_lint "$2"
  expect "(ll-rv) $1" "$3" "${4:-}"
}

# (ll-rv2) a v2-or-later receipt without the section → 1; the same receipt as v1 (no
# line, or 'Receipt: v1') → 0, since the section is mandated only from v2
awk '/^## Intake steps/ {skip = 1; next} skip && /^## / {skip = 0} !skip' "$VCUR" > "$TMP/rv-nosteps.md"
rv_case 'v4 receipt with no Intake steps section' "$TMP/rv-nosteps.md" 1 'missing mandated receipt section: Intake steps'
sed 's/^Receipt: v4$/Receipt: v2/' "$TMP/rv-nosteps.md" > "$TMP/rv-v2-nosteps.md"
rv_case 'the same receipt as v2' "$TMP/rv-v2-nosteps.md" 1 'missing mandated receipt section: Intake steps'
grep -v '^Receipt:' "$TMP/rv-nosteps.md" > "$TMP/rv-v1-bare.md"
rv_case 'the same receipt with no Receipt line (v1)' "$TMP/rv-v1-bare.md" 0
sed 's/^Receipt: v4$/Receipt: v1/' "$TMP/rv-nosteps.md" > "$TMP/rv-v1.md"
rv_case "the same receipt as 'Receipt: v1'" "$TMP/rv-v1.md" 0

# (ll-rv3) a missing key, keys out of order, a key twice — each its own violation
grep -v '^Split:' "$VCUR" > "$TMP/rv-nosplit.md"
rv_case "no 'Split:' line" "$TMP/rv-nosplit.md" 1 "Intake steps has no 'Split:' line"
awk '/^Split:/ {held = $0; next} {print} /^Explore:/ {print held}' "$VCUR" > "$TMP/rv-order.md"
rv_case 'Split after Explore' "$TMP/rv-order.md" 1 "Intake steps 'Split:' comes after 'Explore:'"
awk '{print} /^Sizing:/ {print "Sizing: sonnet"}' "$VCUR" > "$TMP/rv-twice.md"
rv_case "two 'Sizing:' lines" "$TMP/rv-twice.md" 1 "more than one 'Sizing:' line"

# (ll-rv4) a section title used twice is named, at any depth and case — the record's
# own evidence form, '## Checks' twice with the first empty, reported only "Checks has no command"
awk '/^## Checks/ {print "## Checks"; print ""} {print}' "$VCUR" > "$TMP/rv-dup-checks.md"
rv_case "'## Checks' twice, the first empty" "$TMP/rv-dup-checks.md" 1 "section title 'Checks' is used twice"
printf '\n### CONTEXT\n\nagain.\n' > "$TMP/rv-ctx.md"; cat "$VCUR" "$TMP/rv-ctx.md" > "$TMP/rv-dup-ctx.md"
rv_case "'### CONTEXT' after '## Context'" "$TMP/rv-dup-ctx.md" 1 "section title 'CONTEXT' is used twice"

# (ll-rv5) the step line's grammar: an empty or dash outcome, a bulleted or indented key, a sub-heading —
# each refused; CRLF line ends tolerated
sed 's/^Explore: .*$/Explore:/' "$VCUR" > "$TMP/rv-empty.md"
rv_case "an empty 'Explore:' outcome" "$TMP/rv-empty.md" 1 "Intake steps 'Explore:' records no outcome"
sed 's/^Explore: .*$/Explore: —/' "$VCUR" > "$TMP/rv-dash.md"
rv_case "a dash 'Explore:' outcome" "$TMP/rv-dash.md" 1 "Intake steps 'Explore:' records no outcome"
for form in '- Split: not split' '  Split: not split'; do
  sed "s/^Split: .*\$/$form/" "$VCUR" > "$TMP/rv-bullet.md"
  rv_case "the step line '$form'" "$TMP/rv-bullet.md" 1 'Intake steps line is not read as a step'
done
awk '/^Fan-out: ran/ {print "### Later steps"; print ""} {print}' "$VCUR" > "$TMP/rv-sub.md"
rv_case 'a sub-heading inside Intake steps' "$TMP/rv-sub.md" 1 'Intake steps carries a sub-heading'
awk '/^## / {on = /^## Intake steps/} {printf (on ? "%s\r\n" : "%s\n"), $0}' "$VCUR" > "$TMP/rv-crlf.md"
rv_case 'Intake steps with CRLF line ends, heading included' "$TMP/rv-crlf.md" 0

# (ll-rv6) the step line's skip names the operator, as the section's does — the same
# named violation; the operator's form, any case, and the failure form pass
for form in 'Fan-out: skipped — by the session' 'Fan-out: skipped by operatorless default'; do
  sed "s/^Fan-out: ran .*\$/$form/" "$VCUR" > "$TMP/rv-fo-step.md"
  rv_case "the step line '$form'" "$TMP/rv-fo-step.md" 1 'Fan-out skip does not name the operator'
done
for form in "Fan-out: Skipped — By The Operator's call" 'Fan-out: failed — Workflow tool unavailable in this session'; do
  sed "s/^Fan-out: ran .*\$/$form/" "$VCUR" > "$TMP/rv-fo-step.md"
  rv_case "the step line '$form'" "$TMP/rv-fo-step.md" 0
done

# (ll-rv6) the version line is once, before the first '##' heading, in its form
awk '{print} /^Receipt:/ {print $0}' "$VCUR" > "$TMP/rv-two-lines.md"
rv_case "two 'Receipt:' lines" "$TMP/rv-two-lines.md" 1 "carries 2 'Receipt:' lines"
grep -v '^Receipt:' "$VCUR" | awk '{print} /^## Checks$/ {print ""; print "Receipt: v4"}' > "$TMP/rv-in-section.md"
rv_case "'Receipt: v4' inside the Checks section" "$TMP/rv-in-section.md" 1 "'Receipt:' line inside a '##' section"
for bad in 'Receipt: 4' 'Receipt: v0' 'receipt: v4' 'Receipt: v4 draft'; do
  sed "s/^Receipt: v4\$/$bad/" "$VCUR" > "$TMP/rv-form.md"
  rv_case "the version line '$bad'" "$TMP/rv-form.md" 1 'malformed version line'
done

# (ll-rv7) --receipt-version prints the highest version the lint knows — a receipt
# at that version lints, one above it is refused as newer than the lint
known="$(bash "$LINT" --receipt-version 2>/dev/null)" && rc=0 || rc=$?
V6="$FIX/valid-receipt-v6.md"
V7="$FIX/valid-receipt-v7.md"
[[ "$rc" -eq 0 && "$known" == 8 ]] \
  && pass "(ll-rv7) --receipt-version prints 8, the Delegation limits check" \
  || fail "(ll-rv7) --receipt-version — rc=$rc out=$known"
[[ "$known" =~ ^[0-9]+$ ]] || known=8
sed "s/^Receipt: v7\$/Receipt: v$known/" "$V7" > "$TMP/rv-known.md"
rv_case "a receipt at the lint's highest version, v$known" "$TMP/rv-known.md" 0
sed "s/^Receipt: v7\$/Receipt: v$((known + 1))/" "$V7" > "$TMP/rv-newer.md"
rv_case "a receipt at v$((known + 1)), above what the lint knows" "$TMP/rv-newer.md" 1 'newer than this lint knows'

# (ll-rv8) the version line and the steps are receipt-mode only — the ExitPlanMode hook's
# default mode reads neither, so a plan carrying two version lines and a bulleted step lints clean
plan_case "(ll-rv8) two version lines and a bulleted step in an in-plan ledger, default mode" 0 '' \
  "$PLAN_ROW" '' 'Receipt: v2' '## Intake steps' '' '- Split: not split' 'Receipt: v9'

echo "[ledger-lint-selftest] receipt mode: the Options weighed list, from v6"

# Each case is the v6 fixture with one thing changed. Its user-answered and user-delegated intent rows
# carry a bullet; its ticket-sourced intent row, fact rows and open row carry none.
ANSWERED="$(sed -n 's/^| \(D-[0-9]*\) | .* | user-answered | intent |$/\1/p' "$V6")"
DELEGATED="$(sed -n 's/^| \(D-[0-9]*\) | .* | user-delegated | intent |$/\1/p' "$V6")"
OWES_ANSWERED="$ANSWERED row: an intent row with provenance 'user-answered' owes a '- $ANSWERED:' bullet"
ow_case() { # ow_case <label> <receipt> <expected rc> [expected stderr fragment]
  ck_lint "$2"
  expect "(ll-ow) $1" "$3" "${4:-}"
}
ow_answered() { # ow_answered <label> <the user-answered row's bullet text after its id> <expected rc> [expected options named]
  local named=""
  [[ -z "${4:-}" ]] || named="its '- $ANSWERED:' bullet names $4 lettered option(s)"
  awk -v id="- $ANSWERED: " -v b="- $ANSWERED: $2" 'index($0, id) == 1 {print b; next} {print}' "$V6" > "$TMP/ow.md"
  ow_case "$1" "$TMP/ow.md" "$3" "$named"
}

# (ll-ow1) the fixture: two bulleted intent rows; ticket-sourced intent, fact and open rows unbulleted → 0
ck_lint "$V6"
[[ "$rc" -eq 0 ]] && grep -q "receipt v6" <<< "$out" && grep -qE '^\| D-[0-9]+ \| .* \| ticket-sourced \| intent \|$' "$V6" \
  && [[ "$(grep -cE '^- D-[0-9]+: ' "$V6")" -eq 2 && -n "$ANSWERED" && -n "$DELEGATED" ]] \
  && pass "(ll-ow1) v6 receipt whose only unbulleted rows are ticket-sourced intent, fact and open → 0" \
  || fail "(ll-ow1) v6 fixture — rc=$rc out=$out err=$err"

# (ll-ow2) an intent row a human settled with no bullet → 1, naming the row and its provenance
grep -v "^- $ANSWERED: " "$V6" > "$TMP/ow-no-answered.md"
ow_case "no bullet for the user-answered row" "$TMP/ow-no-answered.md" 1 "$OWES_ANSWERED"
grep -v "^- $DELEGATED: " "$V6" > "$TMP/ow-no-delegated.md"
ow_case "no bullet for the user-delegated row" "$TMP/ow-no-delegated.md" 1 "$DELEGATED row: an intent row with provenance 'user-delegated' owes a '- $DELEGATED:' bullet"
awk -v id="- $ANSWERED: " 'index($0, id) == 1 {held = $0; next} {print} /^## Open Regions$/ {print ""; print held}' "$V6" > "$TMP/ow-elsewhere.md"
ow_case "the bullet under Open Regions, outside the Decision Ledger section" "$TMP/ow-elsewhere.md" 1 "$OWES_ANSWERED"
sed "s/^- $ANSWERED: /  - $ANSWERED: /" "$V6" > "$TMP/ow-indented.md"
ow_case "the bullet indented" "$TMP/ow-indented.md" 1 "$OWES_ANSWERED"

# (ll-ow3) a decision bullet with fewer than two distinct lettered options → 1; text outside a marker is not an option
ow_answered "one lettered option" '(a) no retry — the duplicate stays visible. Chosen (a).' 1 1
ow_answered "no lettered option, two options in prose" 'no retry, or retry three times. No new mechanism: none.' 1 0
ow_answered "upper-case markers" '(A) no retry; (B) retry three times.' 1 0
ow_answered "two options with letters outside a marker" '(a) no retry; b) retry three times; option c.' 1 1
ow_answered "two lettered options and an unlettered clause" '(a) no retry; (b) retry three times. No new mechanism: the worker already stops.' 0

# (ll-ow4) the fact-question form passes with no lettered option; with no answer it does not
ow_answered "the fact-question form" 'fact question — the worker runs in one region' 0
ow_answered "the fact-question form with no answer" 'fact question —' 1 0

# (ll-ow5) one lettered option that says 'only viable option' passes; the words with no marker do not
ow_answered "one option, confirmed as the only viable option" '(a) no retry — the only viable option, confirmed by the operator.' 0
ow_answered "'only viable option' with no lettered marker" 'no retry — the only viable option.' 1 0

# (ll-ow6) only the row's first bullet is judged
awk -v id="- $ANSWERED: " '{print} index($0, id) == 1 {print id "(a) a later note."}' "$V6" > "$TMP/ow-second.md"
ow_case "a one-option second bullet after a valid first" "$TMP/ow-second.md" 0
awk -v id="- $ANSWERED: " 'index($0, id) == 1 {print id "(a) a stale first bullet."} {print}' "$V6" > "$TMP/ow-first-bad.md"
ow_case "a one-option first bullet before a valid one" "$TMP/ow-first-bad.md" 1 "its '- $ANSWERED:' bullet names 1 lettered option(s)"

# (ll-ow7) below v6 the list is not checked: the bulletless receipt as v5 → 0
grep -vE '^- D-[0-9]+: ' "$V6" | sed 's/^Receipt: v6$/Receipt: v5/' > "$TMP/ow-v5.md"
ow_case "the receipt with no bullets, as v5" "$TMP/ow-v5.md" 0
grep -vE '^- D-[0-9]+: ' "$V6" > "$TMP/ow-v6-bare.md"
ow_case "the receipt with no bullets, as v6" "$TMP/ow-v6-bare.md" 1 "$OWES_ANSWERED"

# (ll-ow8) the baseline's own example of a quoted answer is a legal bullet → 0
QUOTED="$(sed -n 's/^ *- D-n: \(.*Operator: "[^"]*"\)$/\1/p' "$HERE/../../interviewing-baseline/SKILL.md")"
if [[ -n "$QUOTED" && "$(wc -l <<< "$QUOTED")" -eq 1 ]]; then
  ow_answered "the baseline's example of a bullet that ends with the operator's words" "$QUOTED" 0
else
  fail "(ll-ow8) the baseline has not exactly one '- D-n:' example that ends with 'Operator: \"…\"' — got: $QUOTED"
fi

echo "[ledger-lint-selftest] receipt mode: ## Knowledge source"

# Each case is the v4 fixture with its Knowledge source section swapped for one body (moved to the
# end of the receipt), so its failure names one cause.
awk '/^## Knowledge source$/ {skip = 1; next} skip && /^## / {skip = 0} !skip' "$VCUR" > "$TMP/ks-base.md"
ks_case() { # ks_case <label> <section body> <expected rc> [expected stderr fragment] [receipt version]
  sed "s/^Receipt: v4\$/Receipt: ${5:-v4}/" "$TMP/ks-base.md" > "$TMP/ks.md"
  printf '\n## Knowledge source\n\n%s\n' "$2" >> "$TMP/ks.md"
  ck_lint "$TMP/ks.md"
  expect "(ll-ks) $1" "$3" "${4:-}"
}
ANSWER=$'Provider: <plugin>:<provider-agent>\n\n    Import audit rows are retained.\n\n    Sources:\n    - <kb-page>'

# (ll-ks2) a v3-or-later receipt with no section → 1, naming the three forms; at v2 it is not mandated → 0
cp "$TMP/ks-base.md" "$TMP/ks-absent.md"
ck_lint "$TMP/ks-absent.md"
[[ "$rc" -eq 1 ]] && grep -q "missing mandated receipt section: Knowledge source" <<< "$err" && grep -qF "Knowledge source: none declared" <<< "$err" \
  && pass "(ll-ks2) v4 receipt with no Knowledge source section → 1, naming the section and its forms" \
  || fail "(ll-ks2) missing Knowledge source — rc=$rc err=$err"
sed 's/^Receipt: v4$/Receipt: v2/' "$TMP/ks-base.md" > "$TMP/ks-absent-v2.md"
ck_lint "$TMP/ks-absent-v2.md"
[[ "$rc" -eq 0 ]] && grep -q "knowledge source: absent" <<< "$out" \
  && pass "(ll-ks2) the same receipt as v2 → 0: the section is mandated only from v3" \
  || fail "(ll-ks2) Knowledge source mandated below v3 — rc=$rc err=$err"

# (ll-ks3) each explicit form alone → 0, and the form is reported
ks_case 'the provider answer' "$ANSWER" 0
grep -q "knowledge source: provider" <<< "$out" || fail "(ll-ks3) provider form not reported — out=$out"
ks_case "'Knowledge source: none declared'" 'Knowledge source: none declared' 0
grep -q "knowledge source: none declared" <<< "$out" || fail "(ll-ks3) none-declared form not reported — out=$out"
ks_case "'Knowledge source: failed — <text>'" "Knowledge source: failed — Agent type '<plugin>:<provider-agent>' not found." 0
grep -q "knowledge source: failed" <<< "$out" || fail "(ll-ks3) failed form not reported — out=$out"
ks_case 'a v2 receipt carrying a well-formed section' 'Knowledge source: none declared' 0 '' v2

# (ll-ks4) each refusal → 1, naming its own cause
ks_case 'an empty section' '' 1 'Knowledge source is empty'
ks_case "a bare 'Knowledge source: failed'" 'Knowledge source: failed' 1 "Knowledge source line is neither"
ks_case "'Knowledge source: none'" 'Knowledge source: none' 1 "Knowledge source line is neither"
ks_case 'a provider with no answer' 'Provider: <plugin>:<provider-agent>' 1 'names a provider but carries no answer'
ks_case 'a provider not namespaced' "${ANSWER/<plugin>:<provider-agent>/provider-agent}" 1 "'Provider:' names no namespaced agent type"
ks_case "two 'Provider:' lines" "Provider: a:b"$'\n'"$ANSWER" 1 "carries 2 'Provider:' lines"
ks_case 'none declared and failed together' $'Knowledge source: none declared\nKnowledge source: failed — x' 1 'carries more than one form'
ks_case 'none declared beside an answer' $'Knowledge source: none declared\n\n    an answer anyway' 1 'carries more than one form'
ks_case 'an answer with no Provider line' $'    Import audit rows are retained.' 1 "carries an answer with no 'Provider: <plugin>:<agent>' line"
ks_case 'answer text before the Provider line' $'    Import audit rows are retained.\nProvider: <plugin>:<provider-agent>\n    more' 1 'answer text before its'
# an answer pasted unindented — its table row would be read as this receipt's own D-9
ks_case 'an answer pasted unindented' $'Provider: <plugin>:<provider-agent>\n\n| D-9 | a row from the knowledge base | x | user-answered | intent |' 1 'Knowledge source line is not indented four spaces'
ks_case 'an answer indented two spaces' $'Provider: <plugin>:<provider-agent>\n\n  Import audit rows are retained.' 1 'Knowledge source line is not indented four spaces'
ks_case 'CRLF line ends' "$(printf '%s\r\n' 'Provider: <plugin>:<provider-agent>' '' '    Import audit rows are retained.')" 0

# (ll-ks5) receipt-mode only: an in-plan ledger with a malformed Knowledge source lints clean by default
plan_case "(ll-ks5) a malformed Knowledge source in an in-plan ledger, default mode" 0 '' \
  "$PLAN_ROW" '' '## Knowledge source' '' 'Knowledge source: skipped'

echo "[ledger-lint-selftest] receipt mode: ## Test intent"

# Each case is the v4 fixture with its Test intent section swapped for one body (moved to the end
# of the receipt), so its failure names one cause.
awk '/^## Test intent$/ {skip = 1; next} skip && /^## / {skip = 0} !skip' "$VCUR" > "$TMP/ti-base.md"
ti_case() { # ti_case <label> <section body> <expected rc> [expected stderr fragment] [receipt version]
  sed "s/^Receipt: v4\$/Receipt: ${5:-v4}/" "$TMP/ti-base.md" > "$TMP/ti.md"
  printf '\n## Test intent\n\n%s\n' "$2" >> "$TMP/ti.md"
  ck_lint "$TMP/ti.md"
  expect "(ll-ti) $1" "$3" "${4:-}"
}

# (ll-ti2) a v4 receipt with no section → 1, naming it; the same receipt as v3 → 0 (v1–v3 keep linting clean)
cp "$TMP/ti-base.md" "$TMP/ti-absent.md"
ck_lint "$TMP/ti-absent.md"
[[ "$rc" -eq 1 ]] && grep -q "missing mandated receipt section: Test intent" <<< "$err" \
  && pass "(ll-ti2) v4 receipt with no Test intent section → 1, named" \
  || fail "(ll-ti2) missing Test intent — rc=$rc err=$err"
sed 's/^Receipt: v4$/Receipt: v3/' "$TMP/ti-base.md" > "$TMP/ti-absent-v3.md"
ck_lint "$TMP/ti-absent-v3.md"
[[ "$rc" -eq 0 ]] && grep -q "test intent: absent" <<< "$out" \
  && pass "(ll-ti2) the same receipt as v3 → 0: the section is mandated only from v4" \
  || fail "(ll-ti2) Test intent mandated below v4 — rc=$rc err=$err"

# (ll-ti3) an AC with no intent and no exemption fails, naming it — every missing one, not the first
ti_case 'AC-8 listed with no line' $'ACs: AC-1 AC-8\n\nAC-1: a duplicate import answers 409' 1 'Test intent has no line for AC-8'
ti_case 'two ACs with no line' $'ACs: AC-1 AC-3 AC-4\n\nAC-1: a duplicate import answers 409' 1 'Test intent has no line for AC-4'
grep -qF 'Test intent has no line for AC-3' <<< "$err" || fail "(ll-ti3) the first missing id was not named — err=$err"
# a line for an id the 'ACs:' line does not list
ti_case 'a line for an unlisted id' $'ACs: AC-1\n\nAC-1: a duplicate import answers 409\nAC-7: an upload above 50 MB is refused' 1 'Test intent has a line for AC-7, which the'
# ids are exact strings — AC-01 is not AC-1
ti_case 'AC-01 for AC-1' $'ACs: AC-1\n\nAC-01: a duplicate import answers 409' 1 'Test intent has no line for AC-1'

# (ll-ti4) the explicit forms → 0: an exemption with a reason, any dash; no AC block with a reason; v3 carrying the section
ti_case 'every AC exempt' $'ACs: AC-2\n\nAC-2: exempt - the change is docs only' 0
ti_case "'ACs: none — <reason>'" 'ACs: none — the ticket has no AC block' 0
grep -q "test intent: none — no AC block" <<< "$out" || fail "(ll-ti4) the none form not reported — out=$out"
ti_case 'a v3 receipt carrying a well-formed section' $'ACs: AC-1\n\nAC-1: a duplicate import answers 409' 0 '' v3
ti_case 'CRLF line ends' "$(printf '%s\r\n' 'ACs: AC-1 AC-2' '' 'AC-1: a duplicate import answers 409' 'AC-2: exempt — docs')" 0

# (ll-ti5) each refusal → 1, naming its own cause
ti_case 'an empty section' '' 1 "Test intent has no 'ACs:' line"
ti_case 'an exemption with no reason' $'ACs: AC-1\n\nAC-1: exempt' 1 'Test intent exempts AC-1 with no reason'
ti_case 'a line with no behavior' $'ACs: AC-1\n\nAC-1:' 1 'Test intent line for AC-1 states no behavior'
ti_case "a bare 'ACs: none'" 'ACs: none' 1 "Test intent 'ACs: none' states no reason"
ti_case "an empty 'ACs:' line" $'ACs:\n\nAC-1: x' 1 "Test intent 'ACs:' line lists no id"
ti_case 'a PM-n id in ACs' $'ACs: AC-1 PM-1\n\nAC-1: a duplicate import answers 409' 1 "Test intent 'ACs:' token 'PM-1' is not an AC id"
ti_case 'a comma list in ACs' $'ACs: AC-1, AC-2\n\nAC-1: x\nAC-2: y' 1 "Test intent 'ACs:' token 'AC-1,' is not an AC id"
ti_case 'an id listed twice' $'ACs: AC-1 AC-1\n\nAC-1: x' 1 "Test intent 'ACs:' lists AC-1 twice"
ti_case "two 'ACs:' lines" $'ACs: AC-1\nACs: AC-2\n\nAC-1: x' 1 "carries 2 'ACs:' lines"
ti_case 'two lines for one id' $'ACs: AC-1\n\nAC-1: x\nAC-1: y' 1 'Test intent has more than one line for AC-1'
ti_case 'an AC line before the ACs line' $'AC-1: x\nACs: AC-1' 1 "Test intent line for AC-1 comes before the 'ACs:' line"
ti_case 'a bulleted AC line' $'ACs: AC-1\n\n- AC-1: a duplicate import answers 409' 1 'Test intent line is neither'

# (ll-ti7) 'holds — <existing behavior>' and 'unchecked — <tier and reason>' lint clean, counted apart;
# each with nothing after it is refused, naming the form
ti_case 'a holds and an unchecked line' $'ACs: AC-1 AC-2 AC-3\n\nAC-1: a duplicate import answers 409\nAC-2: holds — an import under 50 MB still lands\nAC-3: Unchecked: api tier, needs the running app' 0
grep -q "test intent: 3 AC(s), 0 exempt, 1 holds, 1 unchecked" <<< "$out" \
  && pass "(ll-ti7) the holds and unchecked counts are reported" || fail "(ll-ti7) counts — out=$out"
ti_case 'a holds line with no behavior' $'ACs: AC-1\n\nAC-1: holds' 1 'Test intent marks AC-1 holds with no behavior'
ti_case 'an unchecked line with no reason' $'ACs: AC-1\n\nAC-1: unchecked —' 1 'Test intent marks AC-1 unchecked with no reason'

# (ll-ti6) receipt-mode only: an in-plan ledger with a malformed Test intent lints clean by default
plan_case "(ll-ti6) a malformed Test intent in an in-plan ledger, default mode" 0 '' "$PLAN_ROW" '' '## Test intent' '' 'AC-1: exempt'

echo "[ledger-lint-selftest] receipt mode: the row an exempt, holds or unchecked line cites, from v7"

# Each case is the v7 fixture with the citation on one form's line swapped, so its failure names one cause.
row_with() { # row_with <provenance> <kind> — the fixture's row id with that provenance and kind
  sed -n "s/^| \(D-[0-9]*\) | .* | $1 | $2 |\$/\1/p" "$V7"
}
EX_ANSWERED="$(row_with user-answered intent)"
EX_DELEGATED="$(row_with user-delegated intent)"
EX_TICKET="$(row_with ticket-sourced intent)"
EX_FACT="$(row_with codebase-derived fact)"
EX_OPEN="$(row_with deferred open)"
EX_UNDECLARED="${EX_OPEN}9"
ex_case() { # ex_case <label> <form> <citation text> <expected rc> [receipt version]
  local ac
  ac="$(sed -n "s/^\(AC-[0-9]*\): $2 — .*/\1/p" "$V7")"
  awk -v ac="$ac: $2 — " -v cite="$3" 'index($0, ac) == 1 {sub(/ \(D-[0-9]+\)$/, cite)} {print}' "$V7" \
    | sed "s/^Receipt: v7\$/Receipt: ${5:-v7}/" > "$TMP/ex.md"
  ck_lint "$TMP/ex.md"
  if [[ -n "$ac" && "$rc" -eq "$4" ]] && { [[ "$4" -eq 0 ]] || { grep -qF "Test intent marks $ac $2" <<< "$err" && [[ "$(grep -c VIOLATION <<< "$err")" -eq 1 ]]; }; }; then
    pass "(ll-ex) $2, $1${5:+, as $5} → $4"
  else
    fail "(ll-ex) $2, $1${5:+, as $5} — rc=$rc err=$err"
  fi
}

# (ll-ex1) the fixture: one line per form, each citing an intent row of another provenance → 0
ck_lint "$V7"
[[ "$rc" -eq 0 && -n "$EX_ANSWERED" && -n "$EX_DELEGATED" && -n "$EX_TICKET" && -n "$EX_FACT" && -n "$EX_OPEN" ]] \
  && grep -q "receipt v7" <<< "$out" && grep -q "1 exempt, 1 holds, 1 unchecked" <<< "$out" \
  && pass "(ll-ex1) the v7 fixture, every form citing an intent row → 0" \
  || fail "(ll-ex1) v7 fixture — rc=$rc out=$out err=$err"

for form in exempt holds unchecked; do
  # (ll-ex2) no operator decision behind the line → 1, naming the criterion and the form
  ex_case 'no row cited' "$form" '' 1
  ex_case 'an undeclared row' "$form" " ($EX_UNDECLARED)" 1
  ex_case 'only a fact row' "$form" " ($EX_FACT)" 1
  ex_case 'only an open row' "$form" " ($EX_OPEN)" 1
  # (ll-ex4) below v7 the same uncited line lints as before
  ex_case 'no row cited' "$form" '' 0 v6
done
# (ll-ex3) each provenance that names an operator decision → 0, a fact row beside it included. One form
# proves it for all three: they share the row lookup, and (ll-ex1) cites an intent row on each.
ex_case 'a user-answered row' exempt " ($EX_ANSWERED)" 0
ex_case 'a user-delegated row' exempt " ($EX_DELEGATED)" 0
ex_case 'a ticket-sourced row' exempt " ($EX_TICKET)" 0
ex_case 'a fact row and an intent row' exempt " ($EX_FACT, $EX_ANSWERED)" 0

# (ll-ex5) an id inside a longer token is no citation
ex_case 'a row id inside a longer token' exempt " (BOARD-$EX_ANSWERED)" 1

# (ll-ex6) a citation is no reason: with only ids after the dash the line is refused at v7, and v6 lints as before
bare_case() { # bare_case <form> <text after the dash> <expected rc> <receipt version>
  local ac missing=reason
  [[ "$1" != holds ]] || missing=behavior
  ac="$(sed -n "s/^\(AC-[0-9]*\): $1 — .*/\1/p" "$V7")"
  sed -e "s/^\(AC-[0-9]*: $1 — \).*/\1$2/" -e "s/^Receipt: v7\$/Receipt: $4/" "$V7" > "$TMP/ex-bare.md"
  ck_lint "$TMP/ex-bare.md"
  if [[ -n "$ac" && "$rc" -eq "$3" ]] && { [[ "$3" -eq 0 ]] || { grep -qE "Test intent .*$ac .*with no $missing" <<< "$err" && [[ "$(grep -c VIOLATION <<< "$err")" -eq 1 ]]; }; }; then
    pass "(ll-ex6) $1 — $2, as $4 → $3"
  else
    fail "(ll-ex6) $1 — $2, as $4 — rc=$rc err=$err"
  fi
}
for form in exempt holds unchecked; do
  bare_case "$form" "$EX_ANSWERED, $EX_DELEGATED" 1 v7
done
bare_case exempt "($EX_ANSWERED)" 0 v6

echo "[ledger-lint-selftest] receipt mode: what a delegation does not cover, from v8"

# Each case is the v7 fixture with its version line raised and one row, with its bullet, swapped in for a
# row of the fixture. A refusal is the only violation, so a case names one cause.
dl_case() { # dl_case <label> <row id> <the row from its Resolution on> <bullet text, or ''> <expected rc> [violation] [receipt version]
  awk -v id="$2" -v row="| $2 | How a failed import is retried | $3 |" -v bullet="${4:+- $2: $4}" '
    index($0, "| " id " |") == 1 {print row; next}
    index($0, "- " id ": ") == 1 {next}
    {print}
    /^Options weighed:$/ {print ""; if (bullet != "") print bullet}' "$V7" \
    | sed "s/^Receipt: v7\$/Receipt: ${7:-v8}/" > "$TMP/dl.md"
  ck_lint "$TMP/dl.md"
  if [[ "$rc" -eq "$5" ]] && { [[ "$5" -eq 0 ]] || { grep -qF -- "$2 row: ${6:-}" <<< "$err" && [[ "$(grep -c VIOLATION <<< "$err")" -eq 1 ]]; }; }; then
    pass "(ll-dl) $1 → $5"
  else
    fail "(ll-dl) $1 — rc=$rc err=$err"
  fi
}
DL_PLAIN='a delegated bullet with the words'
DL_DEPARTS='a delegated row departs from the ticket'
DL_FACT='a fact row has a bullet with 2 lettered options'
DL_COMMENT='an intent row that is'
DELEGATED_ROW='The worker retries three times. | user-delegated | intent'
DEPARTING_ROW='No retry. Departs from AC-1: the import is retried once.'
TICKET='https://example.invalid/tracker/PROJ-9999'
JIRA_COMMENT='https://example.invalid/browse/PROJ-9999?focusedCommentId=10234&page=com.atlassian.jira.plugin.system.issuetabpanels%3Acomment-tabpanel#x'

# (ll-dl1) the words in a delegated bullet: every shape but the two forms → 1
dl_plain() { # dl_plain <label> <bullet text> <expected rc>
  dl_case "$1" "$EX_DELEGATED" "$DELEGATED_ROW" "$2" "$3" "$DL_PLAIN"
}
dl_plain "the plain option on (b), (a) chosen" '(a) retry three times — a new loop; (b) No new mechanism: the queue drops it — loses the import. The agent (user-delegated) chose (a) because imports matter.' 1
grep -qF "'(x) No new mechanism'" <<< "$err" && grep -qF "'No new mechanism: none found — search <cmd>'" <<< "$err" \
  && pass "(ll-dl1) the message gives both forms that pass" || fail "(ll-dl1) the message lacks a form — err=$err"
dl_plain "the plain option only in the question text" '(a) retry three times — a new loop; (b) retry forever — a stuck queue. No new mechanism: in the question text — loses the import. The agent chose (a) because it ends.' 1
dl_plain "a chosen plain option beside the question-text clause" '(a) No new mechanism: the queue drops it; (b) retry. No new mechanism: in the question text — loses the import. The agent chose (a) because it is enough.' 1
dl_plain "a label that no letter has" '(a) retry three times — a new loop; (b) the plain path, "No new mechanism" — loses the import. The agent chose (b) because it is enough.' 1
dl_plain "a labeled bullet with no 'chose (x)'" '(a) No new mechanism: the queue drops it — loses the import; (b) retry three times — a new loop.' 1
dl_plain "a second 'chose (x)' on another option" '(a) No new mechanism: the queue drops it; (b) retry. The agent chose (a) because it is enough. Then the agent chose (b) because imports matter.' 1
dl_plain "two options with the label" '(a) No new mechanism: the queue drops it; (b) No new mechanism: the user retries. The agent chose (a) because it is enough.' 1
dl_plain "'none found' with no search" '(a) retry three times; (b) retry forever. No new mechanism: none found. The agent chose (a) because it ends.' 1
dl_plain "the labeled option chosen" '(a) retry three times — a new loop; (b) No new mechanism: the queue drops it — loses nothing. The agent (user-delegated) chose (b) because it is enough.' 0
# shellcheck disable=SC2016  # markdown backticks
dl_plain "the none-found form with its search" '(a) retry three times; (b) retry forever. No new mechanism: none found — search `grep -rn retry src`. The agent chose (a) because it ends.' 0
dl_plain "a bullet without the words" '(a) retry three times; (b) retry forever. The agent chose (a) because it ends.' 0
dl_case "a user-answered row that chose against the plain option" "$EX_ANSWERED" 'The worker retries three times. | user-answered | intent' \
  '(a) retry three times — a new loop; (b) No new mechanism: the queue drops it — loses the import. The operator chose (a) because imports matter.' 0

# (ll-dl2) a departure is the operator's
DL_TWO='(a) no retry — the user sees the error; (b) one retry — a new loop. (a) is simpler.'
dl_case "a delegated departure" "$EX_DELEGATED" "$DEPARTING_ROW | user-delegated | intent" "$DL_TWO" 1 "$DL_DEPARTS"
dl_case "a delegated departure with a sentence after it" "$EX_DELEGATED" "$DEPARTING_ROW Added in build: the queue has no loop. | user-delegated | intent" "$DL_TWO" 1 "$DL_DEPARTS"
dl_case "the same departure, user-answered" "$EX_ANSWERED" "$DEPARTING_ROW | user-answered | intent" "$DL_TWO" 0

# (ll-dl3) a fact row holds no choice
# shellcheck disable=SC2016  # markdown backticks
FACT_ROW='The queue retries once. run: `grep -c retry src/queue.ts` → 1 | codebase-derived | fact'
dl_case "a fact row with two lettered options" "$EX_FACT" "$FACT_ROW" "$DL_TWO" 1 "$DL_FACT"
dl_case "a fact row with one letter in its bullet" "$EX_FACT" "$FACT_ROW" 'the queue decides, see (a) in its docs.' 0

# (ll-dl4) a ticket-sourced choice cites the comment that made it
dl_case "a ticket-sourced choice that links only the ticket" "$EX_TICKET" "No retry, per $TICKET | ticket-sourced | intent" '' 1 "$DL_COMMENT"
dl_case "a ticket-sourced choice with the word after the link" "$EX_TICKET" "No retry, per $TICKET (see #comment-7) | ticket-sourced | intent" '' 1 "$DL_COMMENT"
dl_case "a GitHub comment link" "$EX_TICKET" "No retry, per $TICKET#issuecomment-1234567 | ticket-sourced | intent" '' 0
dl_case "a Jira comment link" "$EX_TICKET" "No retry, per $JIRA_COMMENT | ticket-sourced | intent" '' 0
dl_case "a ticket-sourced fact that links only the ticket" "$EX_FACT" "The parent says one retry: $TICKET | ticket-sourced | fact" '' 0

# (ll-dl5) one receipt with every refused row: four violations as v8, none as v7 or at a pushed head
awk -v d="$EX_DELEGATED" -v f="$EX_FACT" -v t="$EX_TICKET" -v ticket="$TICKET" -v departs="$DEPARTING_ROW" -v fact="$FACT_ROW" '
  index($0, "| " d " |") == 1 {print "| " d " | Retry | " departs " | user-delegated | intent |"; next}
  index($0, "| " f " |") == 1 {print "| " f " | Retry today | " fact " |"; next}
  index($0, "| " t " |") == 1 {print "| " t " | The API tier | Not run, per " ticket " | ticket-sourced | intent |"; next}
  index($0, "- " d ": ") == 1 {
    print "- " d ": (a) no retry; (b) No new mechanism: the queue drops it. The agent chose (a) because it is simple."
    print "- " f ": (a) one retry; (b) no retry."; next}
  {print}' "$V7" > "$TMP/dl-all-v7.md"
sed 's/^Receipt: v7$/Receipt: v8/' "$TMP/dl-all-v7.md" > "$TMP/dl-all.md"
ck_lint "$TMP/dl-all.md"
[[ "$rc" -eq 1 && "$(grep -c VIOLATION <<< "$err")" -eq 4 ]] \
  && pass "(ll-dl5) a v8 receipt with all four rows → 1, four violations" || fail "(ll-dl5) all four rows — rc=$rc err=$err"
ck_lint "$TMP/dl-all-v7.md"; expect "(ll-dl5) the same receipt as v7" 0
LEDGER_LINT_REPO_ROOT="$TMP" ck_lint "$TMP/dl-all.md"; expect "(ll-dl5) the same v8 record at a pushed head" 0

# (ll-dl6) the way out of a refusal: the row waits under a pause-and-ask region, then carries the answer
DL_PARKED='(a) retry three times — a new loop; (b) No new mechanism: the queue drops it — loses the import. The recommendation is (a).'
dl_case "a deferred row that keeps its options" "$EX_OPEN" 'Parked under OR-1. Owner: the operator. | deferred | open' "$DL_PARKED" 0
dl_case "the same row, user-answered against the plain option" "$EX_OPEN" 'The worker retries three times. | user-answered | intent' \
  "$DL_PARKED The operator chose (a) because imports matter." 0

echo
echo "[ledger-lint-selftest] summary: $PASS passed, $FAIL failed"
exit $FAIL
