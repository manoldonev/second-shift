#!/usr/bin/env bash
# issue-forms-selftest.sh — structural validation of the .github/ISSUE_TEMPLATE
# feedback issue forms. CI (.github/workflows/ci.yml) validates the same forms
# against GitHub's real issue-forms/issue-config JSON Schema via check-jsonschema, which
# catches YAML that does not parse, an illegal `type:`, a misplaced key, a bad `render:`
# language, or a malformed `id`. This selftest owns what that schema structurally cannot:
# `id` uniqueness (the schema's `uniqueItems` applies only to dropdown `options`), `render:`
# co-occurring with `validations.required: true` (the schema has no `not` keyword), and the
# doctor-report field that every form offers.
#
# Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
TPL="$ROOT/.github/ISSUE_TEMPLATE"
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }

# Scan one form's body items in order and emit "<id>\t<has_render>\t<required>" per
# top-level `- type:` block (markdown blocks carry no id, so their first field is empty).
# Anchored to block boundaries, same idiom as field_required below, so a value from one
# field is never attributed to its neighbor.
extract_blocks() { # $1 = path
  awk '
    function flush() { if (started) printf "%s\t%s\t%s\n", id, hasrender, required }
    /^[[:space:]]*-[[:space:]]*type:/ { flush(); started = 1; id = ""; hasrender = "0"; required = ""; next }
    started && $0 ~ "^[[:space:]]*id:[[:space:]]*" {
      v = $0; sub(/^[[:space:]]*id:[[:space:]]*/, "", v); gsub(/[[:space:]]/, "", v); id = v
    }
    started && $0 ~ "^[[:space:]]*render:" { hasrender = "1" }
    started && $0 ~ "^[[:space:]]*required:" {
      v = $0; sub(/^[[:space:]]*required:[[:space:]]*/, "", v); gsub(/[[:space:]]/, "", v); required = v
    }
    END { flush() }
  ' "$1"
}

# id uniqueness within one form. The schema's uniqueItems constraint applies only to
# dropdown `options`, not to field ids — a copy-pasted block with the same id validates
# fine against the schema and only breaks at render/submission time.
check_id_uniqueness() { # $1 = form (basename, no .yml)
  local path="$TPL/$1.yml" dup
  dup="$(extract_blocks "$path" | awk -F'\t' '$1 != "" {print $1}' | sort | uniq -d)"
  if [[ -n "$dup" ]]; then
    bad "$1: duplicate field id(s): $(echo "$dup" | tr '\n' ' ')"
  else
    ok "$1: field ids unique"
  fi
}

# render + validations.required: true together is schema-legal (no `not` keyword exists
# for it) but is this ticket's own headline uncatchable example — a `render:` hint on a
# field GitHub also demands non-empty makes no sense (render only applies to freeform
# textarea display), so it stays owned locally.
check_render_not_required() { # $1 = form (basename, no .yml)
  local path="$TPL/$1.yml" offenders
  offenders="$(extract_blocks "$path" | awk -F'\t' '$2=="1" && $3=="true" {print $1}')"
  if [[ -n "$offenders" ]]; then
    bad "$1: field(s) combine render: with required: true: $(echo "$offenders" | tr '\n' ' ')"
  else
    ok "$1: no render+required combination"
  fi
}

# Extract ONE field's `required:` value: scan from `id: <field>` to the start of the
# next list item (`- type:`), and report the `required:` found inside that window.
# Anchoring to the field is the whole point — a file-wide grep cannot tell which
# field it matched. Prints "true" | "false" | "" (field absent, or carries no key).
field_required() { # $1 = path, $2 = field id
  awk -v want="$2" '
    /^[[:space:]]*-[[:space:]]*type:/ { inblock = 0 }
    $0 ~ "^[[:space:]]*id:[[:space:]]*" want "[[:space:]]*$" { inblock = 1; next }
    inblock && /^[[:space:]]*required:/ {
      v = $0
      sub(/^[[:space:]]*required:[[:space:]]*/, "", v)
      gsub(/[[:space:]]/, "", v)
      print v
      exit
    }
  ' "$1"
}

echo "issue-forms selftest:"

# Chooser config.
if [[ -f "$TPL/config.yml" ]]; then
  ok "config.yml present"
else
  bad "config.yml missing"
fi

# Discovered by glob, not named: a new form is covered on arrival with no selftest edit.
FORMS=()
for path in "$TPL"/*.yml; do
  [[ -f "$path" ]] || continue
  base="$(basename "$path" .yml)"
  [[ "$base" == "config" ]] && continue
  FORMS+=("$base")
done

for f in "${FORMS[@]}"; do
  check_id_uniqueness "$f"
  check_render_not_required "$f"
done

# Explicit, not derived from FORMS: a glob cannot see a form that is gone.
KNOWN_FORMS=(pipeline-aborted config-lint-disagreement review-false-positive)
for f in "${KNOWN_FORMS[@]}"; do
  [[ -f "$TPL/$f.yml" ]] || bad "$f.yml missing"
done

# Every form must still OFFER the doctor --report bundle as its own field, whether or
# not it is required. Anchored to the field id, so deleting the field fails even though
# the intro markdown still mentions `--report`.
for f in "${FORMS[@]}"; do
  if [[ -n "$(field_required "$TPL/$f.yml" doctor-report)" ]]; then
    ok "$f: carries a doctor-report field"
  else
    bad "$f: doctor-report field is gone (intro prose mentioning --report does not count)"
  fi
done

if [[ "$FAILS" -gt 0 ]]; then echo "issue-forms selftest: $FAILS FAILURE(S)"; exit "$FAILS"; fi
echo "issue-forms selftest: all green"
