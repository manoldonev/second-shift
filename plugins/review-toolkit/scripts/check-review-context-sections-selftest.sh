#!/usr/bin/env bash
# Selftest for check-review-context-sections.sh + section-catalog.txt.
# Covers the #67 acceptance: the acme 5-H2 fixture (only the alias flagged, 7 H1s
# silent), the M1 / empty-body / M4 mutation outcomes at the preflight venue, the
# coverage-cannot-fail-exit invariant, the .known-sections escape hatch, and the
# catalog<->extension-points.md template lockstep.
set -euo pipefail

# Hermetic hygiene (mirrors check-review-context-selftest.sh): a verify run exports
# pipeline seam vars that the tools honor as overrides — unset them so this selftest owns its
# environment. NOTE: SECOND_SHIFT_SECTION_CATALOG is intentionally left UNSET so the script
# resolves the REAL shipped catalog ($SCRIPT_DIR/section-catalog.txt) — the lockstep case
# depends on testing the real catalog against the real docs.
unset SECOND_SHIFT_CONFIG SECOND_SHIFT_REPO_ROOT SECOND_SHIFT_EXTENSION_MANIFEST \
      SECOND_SHIFT_SECTION_CATALOG BRANCH_PREFIX 2>/dev/null || true

HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="$HERE/check-review-context-sections.sh"
CATALOG="$HERE/section-catalog.txt"
#
# docs/extension-points.md is a REPO artifact and ships inside no plugin, so from a
# marketplace install it is structurally absent and its absence says nothing about drift.
# Distinguish the two by probing the tree INTRINSICALLY — never by an environment variable a
# harness could export, which would drain the signal for the consumer who runs this suite
# straight from their own install, the exact case the skip exists for. The `ROOT=` up-count is
# this suite's own walk to its artifact; the marker test below is byte-shared with the
# dev-pipeline copy by the `monorepo-probe` LOCKSTEP markers.
ROOT="$HERE/../../.."
# LOCKSTEP-BEGIN monorepo-probe
if [[ -f "$ROOT/.claude-plugin/marketplace.json" && -d "$ROOT/plugins" ]]; then
  IN_MONOREPO=1
else
  IN_MONOREPO=0
fi
# LOCKSTEP-END monorepo-probe
DOCS="$ROOT/docs/extension-points.md"
# Set only when the lockstep case below cannot run because its repo-only artifact is absent
# AND this tree is not the monorepo. Consumed at the tail: the suite exits 77 — the named,
# counted skip tools/install-topology-selftest.sh hoists — and it does so ONLY if no other
# assertion failed. A real failure always outranks a skip.
SKIP_REASON=""
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# Hermetic plugin root: a minimal review-lead SKILL.md carrying the panel line the effective-
# registry parser keys on. The catalog stays the REAL one (see note above).
mkdir -p "$TMP/plugin/skills/review-lead"
cat > "$TMP/plugin/skills/review-lead/SKILL.md" <<'MD'
choose from the effective reviewer registry — the plugin-shipped panel (security-reviewer, performance-reviewer, db-reviewer, a11y-reviewer, complexity-reviewer, maintainability-reviewer) plus/minus config deltas.
MD
export SECOND_SHIFT_PLUGIN_ROOT="$TMP/plugin"

# ---- fixture builder: acme's five real H2s + seven per-reviewer H1 files ----
build_acme() {  # $1 = root ; optional $2 = maturity heading override
    local root="$1" maturity="${2:-## Maturity calibration (MVP stage)}"
    mkdir -p "$root/.claude/second-shift/review-context"
    cat > "$root/.claude/second-shift/review-context.md" <<MD
# Review context — Acme Web

## Owned elsewhere — pointers, not values
The severity ladder lives in docs/; this file points, not restates.

## Stack
Next.js app router, BullMQ workers, Postgres + pgvector.

## Repo topology & package architecture
pnpm workspaces: apps/web, apps/api, packages/*.

$maturity
Pre-auth MVP: no ownership parameter or tenant guards exist yet.

## Domain test edge cases (test-coverage severity examples)
Empty-cart checkout, duplicate webhook delivery.
MD
    local r
    for r in a11y-reviewer performance-reviewer maintainability-reviewer \
             complexity-reviewer test-coverage-reviewer pipeline-reviewer db-reviewer; do
        cat > "$root/.claude/second-shift/review-context/$r.md" <<MD
# $r — Acme Web
Repo-specific notes for this reviewer.
MD
    done
}

# ---- (1) AC-1: acme fixture, DEFAULT venue -> exactly the alias flagged --------------
build_acme "$TMP/r1"
RC=0; OUT="$(bash "$CHECK" "$TMP/r1" 2>&1)" || RC=$?
n_alias=$(printf '%s\n' "$OUT" | grep -c 'ALIAS:' || true)
n_offcat=$(printf '%s\n' "$OUT" | grep -c 'OFF-CATALOG:' || true)
n_empty=$(printf '%s\n' "$OUT" | grep -c 'EMPTY-SECTION:' || true)
if [ "$RC" -eq 0 ] && [ "$n_alias" -eq 1 ] && [ "$n_offcat" -eq 0 ] && [ "$n_empty" -eq 0 ] \
   && grep -q 'Maturity calibration (MVP stage)' <<<"$OUT"; then
    ok "AC-1: acme fixture (default) -> exactly the alias flagged; 4 other H2s + 7 H1s silent"
else
    bad "AC-1: expected exactly 1 alias finding at default (rc=$RC alias=$n_alias offcat=$n_offcat empty=$n_empty)"
fi

# ---- (2) AC-2: M1 (rename alias -> novel) at --preflight -> NOT red, coverage discloses --
build_acme "$TMP/r2" "## Historical notes"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r2" 2>&1)" || RC=$?
# The "preflight OK" line is asserted on BOTH sides of its condition — here on the green
# side and on the red side in (3). Its guard (`[ "$RC" -eq 0 ]`) is a live mutation site that
# entered the swept window when comment lines stopped enumerating (#579); asserting only that
# preflight is green cannot see the line move to the wrong branch.
if [ "$RC" -eq 0 ] && grep -q 'context-coverage:' <<<"$OUT" \
   && grep -q 'security-reviewer' <<<"$OUT" \
   && grep -q 'preflight OK' <<<"$OUT"; then
    ok "AC-2 (M1): rename-to-novel is WARN + coverage-disclosed (security-reviewer degraded), NOT red"
else
    bad "AC-2 (M1): expected exit 0 + coverage line naming security-reviewer + the preflight-OK line (rc=$RC)"
fi

# ---- (3) AC-2: present-but-empty catalog section at --preflight -> RED -------------------
mkdir -p "$TMP/r3/.claude/second-shift"
cat > "$TMP/r3/.claude/second-shift/review-context.md" <<'MD'
# Review context — Repo

## Stack

## Maturity stage
Pre-auth MVP.
MD
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r3" 2>&1)" || RC=$?
if [ "$RC" -ne 0 ] && grep -q 'EMPTY-SECTION:.*Stack' <<<"$OUT" \
   && ! grep -q 'preflight OK' <<<"$OUT"; then
    ok "AC-2 (empty-body): a present-but-empty catalog section is RED at --preflight, and says nothing about being OK"
else
    bad "AC-2 (empty-body): expected non-zero exit + EMPTY-SECTION for Stack + NO preflight-OK line (rc=$RC)"
fi

# ---- (4) AC-2: M4 empty file -> NOT red; coverage discloses -----------------------------
mkdir -p "$TMP/r4/.claude/second-shift"
: > "$TMP/r4/.claude/second-shift/review-context.md"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r4" 2>&1)" || RC=$?
RC_REP=0; REP="$(bash "$CHECK" --report "$TMP/r4" 2>&1)" || RC_REP=$?
if [ "$RC" -eq 0 ] && [ "$RC_REP" -eq 0 ] && grep -q '0/12 catalog sections present' <<<"$REP" \
   && ! grep -q 'intake' <<<"$REP"; then
    ok "AC-2 (M4 empty-file): NOT red; coverage line discloses 0/12 sections present (no intake-context.md: its section neither counts nor degrades)"
else
    bad "AC-2 (M4): expected exit 0 (preflight=$RC report=$RC_REP) + '0/12 ... present' coverage, no intake reader: $REP"
fi

# ---- (5) AC-3: coverage cannot contribute to exit (--report always 0) -------------------
r5_ok=1
for d in "$TMP/r1" "$TMP/r3"; do
    bash "$CHECK" --report "$d" >/dev/null 2>&1 || r5_ok=0
done
[ "$r5_ok" -eq 1 ] && ok "AC-3: --report exits 0 even over alias/empty-body fixtures" \
    || bad "AC-3: --report must never contribute to the exit code"

# ---- (6) AC-3: escape hatch (.known-sections AND section: in .known-extensions) ----------
mkdir -p "$TMP/r6/.claude/second-shift"
cat > "$TMP/r6/.claude/second-shift/review-context.md" <<'MD'
# Review context — Repo

## Services stack
Custom, intentional.

## Feature flags
Also intentional.
MD
printf 'Services stack\n' > "$TMP/r6/.claude/second-shift/.known-sections"
printf 'section:Feature flags\n' > "$TMP/r6/.claude/second-shift/.known-extensions"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r6" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && ! grep -q 'OFF-CATALOG:' <<<"$OUT"; then
    ok "AC-3: .known-sections + section: in .known-extensions silence off-catalog headings"
else
    bad "AC-3: escape hatch should silence both novel headings (rc=$RC): $(printf '%s' "$OUT" | grep OFF-CATALOG || true)"
fi

# ---- (7) AC-3: catalog <-> extension-points.md template lockstep ------------------------
# Template section names = the `^## ` lines inside the ```markdown fence under
# "## Authoring the review-context surface". Catalog active names = status active rows.
if [ -f "$DOCS" ]; then
    tmpl="$(awk '
        /^## Authoring the review-context surface/ {inSec=1}
        inSec && /^```/ {fence=!fence; next}
        inSec && fence && /^## / {h=$0; sub(/^## /,"",h); print h}
        inSec && !fence && /^## / && !/Authoring the review-context surface/ {exit}
    ' "$DOCS" | sort -u)"
    # The active names of one target file (the fourth column; absent = review-context.md).
    catalog_active_of() {  # $1 = target file
        awk -F'|' -v want="$1" '
            /^[[:space:]]*#/ {next}
            NF>=3 {
                name=$1; st=$3; f=$4;
                gsub(/^[[:space:]]+|[[:space:]]+$/,"",name); gsub(/^[[:space:]]+|[[:space:]]+$/,"",st);
                gsub(/^[[:space:]]+|[[:space:]]+$/,"",f); if (f=="") f="review-context.md";
                if (st=="active" && f==want) print name;
            }' "$CATALOG" | sort -u
    }
    catalog_active="$(catalog_active_of review-context.md)"
    if [ "$tmpl" = "$catalog_active" ] && [ -n "$tmpl" ]; then
        ok "AC-3: catalog active names == extension-points.md template H2s (lockstep)"
    else
        bad "AC-3: lockstep drift between catalog and docs template"
        echo "    --- template ---"; printf '%s\n' "$tmpl" | sed 's/^/      /'
        echo "    --- catalog ----"; printf '%s\n' "$catalog_active" | sed 's/^/      /'
    fi
    # #1032: the intake-context.md rows against their own docs template
    itmpl="$(awk '
        /^## Authoring the intake-context surface/ {inSec=1}
        inSec && /^```/ {fence=!fence; next}
        inSec && fence && /^## / {h=$0; sub(/^## /,"",h); print h}
        inSec && !fence && /^## / && !/Authoring the intake-context surface/ {exit}
    ' "$DOCS" | sort -u)"
    icatalog="$(catalog_active_of intake-context.md)"
    if [ "$itmpl" = "$icatalog" ] && [ -n "$itmpl" ]; then
        ok "#1032: catalog intake-context.md names == extension-points.md intake-context template H2s (lockstep)"
    else
        bad "#1032: lockstep drift between the catalog's intake-context.md rows and the docs template"
        echo "    --- template ---"; printf '%s\n' "$itmpl" | sed 's/^/      /'
        echo "    --- catalog ----"; printf '%s\n' "$icatalog" | sed 's/^/      /'
    fi
    qtmpl="$(awk '
        /^## Authoring the qa-context surface/ {inSec=1}
        inSec && /^```/ {fence=!fence; next}
        inSec && fence && /^## / {h=$0; sub(/^## /,"",h); print h}
        inSec && !fence && /^## / && !/Authoring the qa-context surface/ {exit}
    ' "$DOCS" | sort -u)"
    qcatalog="$(catalog_active_of qa-context.md)"
    if [ "$qtmpl" = "$qcatalog" ] && [ -n "$qtmpl" ]; then
        ok "catalog qa-context.md names == extension-points.md qa-context template H2s (lockstep)"
    else
        bad "lockstep drift between the catalog's qa-context.md rows and the docs template"
        echo "    --- template ---"; printf '%s\n' "$qtmpl" | sed 's/^/      /'
        echo "    --- catalog ----"; printf '%s\n' "$qcatalog" | sed 's/^/      /'
    fi
    # every alias target must be an active catalog name
    bad_alias=0
    while IFS='|' read -r _ _ st; do
        st="$(printf '%s' "$st" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
        case "$st" in deprecated-alias-of:*)
            tgt="${st#deprecated-alias-of:}"
            printf '%s\n' "$catalog_active" | grep -Fxq "$tgt" || { bad_alias=1; echo "    alias -> unknown target: $tgt"; }
        esac
    done < "$CATALOG"
    [ "$bad_alias" -eq 0 ] && ok "AC-3: every deprecated-alias-of target is an active catalog section" \
        || bad "AC-3: an alias points at a non-active target"
elif [ "$IN_MONOREPO" -eq 1 ]; then
    bad "AC-3: docs/extension-points.md not found at $DOCS (lockstep cannot run)"
else
    SKIP_REASON="SKIP: docs/extension-points.md is a repo-only artifact, unreachable from an install — the catalog/docs-template lockstep did not run"
fi

# ---- (8) --verbose surfaces novel headings + coverage in the default (mid-run) venue ----
# Default mode suppresses OFF-CATALOG/coverage; --verbose must reveal both.
RC=0; OUT="$(bash "$CHECK" --verbose "$TMP/r1" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'OFF-CATALOG:' <<<"$OUT" \
   && grep -q 'context-coverage:' <<<"$OUT"; then
    ok "--verbose surfaces novel headings + coverage in the default venue (suppressed without it)"
else
    bad "--verbose should reveal OFF-CATALOG + coverage in default mode (rc=$RC)"
fi

# ---- (9) headings inside code fences are NOT linted (a quoted alias example is clean) ----
mkdir -p "$TMP/r9/.claude/second-shift"
cat > "$TMP/r9/.claude/second-shift/review-context.md" <<'MD'
# Review context — Repo

## Stack
Rails monolith. The old heading spelling was:

```markdown
## Maturity calibration (MVP stage)
```

## Maturity stage
Pre-auth MVP.
MD
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r9" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && ! grep -q 'ALIAS:' <<<"$OUT"; then
    ok "fenced alias example is not linted (fence-aware heading walk)"
else
    bad "a heading quoted inside a code fence must not trip the alias gate (rc=$RC)"
fi

# ---- (10) H3 subsections are section CONTENT: H2 counts present, H3s never flagged ------
mkdir -p "$TMP/r10/.claude/second-shift"
cat > "$TMP/r10/.claude/second-shift/review-context.md" <<'MD'
# Review context — Repo

## Stack

### Frontend
Next.js app router.

### Backend
NestJS + Postgres.
MD
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r10" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && ! grep -q 'EMPTY-SECTION:' <<<"$OUT" \
   && ! grep -q 'OFF-CATALOG: "## Frontend"' <<<"$OUT"; then
    ok "H2 organized into H3 subsections is one present section (H3 = content, not a section)"
else
    bad "H3 subsections must not make the H2 empty or appear as sections (rc=$RC out=$(printf '%s' "$OUT" | head -3))"
fi

# ---- (11) TODO:-prefixed body is a placeholder -> EMPTY-SECTION red at preflight --------
mkdir -p "$TMP/r11/.claude/second-shift"
cat > "$TMP/r11/.claude/second-shift/review-context.md" <<'MD'
# Review context — Repo

## Stack
TODO: describe the stack here
MD
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/r11" 2>&1)" || RC=$?
if [ "$RC" -ne 0 ] && grep -q 'EMPTY-SECTION: "## Stack"' <<<"$OUT"; then
    ok "TODO:-prefixed body counts as placeholder -> red at preflight (docs promise held)"
else
    bad "a TODO:-prefixed body must be EMPTY-SECTION red at preflight (rc=$RC)"
fi

# ---- (12) #1032 AC-11: intake-context.md is a second target --------------------------------
# A misspelled section is flagged, an empty one is red at --preflight, a filled one is covered —
# as for review-context.md. Headings are checked against their own file's sections only.
ic() {  # ic <root> <intake-context body> — writes .claude/second-shift/intake-context.md
    mkdir -p "$1/.claude/second-shift"; printf '%s\n' "$2" > "$1/.claude/second-shift/intake-context.md"
}
ic "$TMP/i1" '# Intake context — Repo

## Knowledge source
Provider: <plugin>:<provider-agent>
Question: What does the knowledge base say about {title}?'
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/i1" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'preflight OK' <<<"$OUT" && grep -q 'context-coverage: 1/1 catalog sections present; no degraded readers' <<<"$OUT" \
   && ! grep -q 'OFF-CATALOG' <<<"$OUT"; then
    ok "#1032: an intake-context.md-only repo is linted: a filled '## Knowledge source' is covered (1/1), preflight OK"
else
    bad "#1032: a filled intake-context.md should be clean and covered (rc=$RC): $OUT"
fi

ic "$TMP/i2" '# Intake context — Repo

## Knowledge sources
Provider: <plugin>:<provider-agent>'
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/i2" 2>&1)" || RC=$?
if grep -q 'OFF-CATALOG: "## Knowledge sources" in .claude/second-shift/intake-context.md' <<<"$OUT" \
   && grep -q 'degraded readers: intake' <<<"$OUT"; then
    ok "#1032: a misspelled section in intake-context.md is flagged, and its absence names the /intake reader"
else
    bad "#1032: a misspelled intake-context.md section should be flagged with the intake reader degraded (rc=$RC): $OUT"
fi

ic "$TMP/i3" '# Intake context — Repo

## Knowledge source

## Notes
Kept by the platform team.'
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/i3" 2>&1)" || RC=$?
if [ "$RC" -ne 0 ] && grep -q 'EMPTY-SECTION: "## Knowledge source" in .claude/second-shift/intake-context.md' <<<"$OUT" \
   && ! grep -q 'preflight OK' <<<"$OUT"; then
    ok "#1032: an empty '## Knowledge source' in intake-context.md is RED at --preflight"
else
    bad "#1032: an empty intake-context.md section should be EMPTY-SECTION red (rc=$RC): $OUT"
fi

# F-19: the reader of an absent intake-context section is reported, not filtered out as an unknown
# reviewer. The hermetic registry above is known (non-empty), so an undeclared token would be dropped.
ic "$TMP/i4" '# Intake context — Repo'
RC=0; REP="$(bash "$CHECK" --report "$TMP/i4" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'context-coverage: 0/1 catalog sections present; degraded readers: intake' <<<"$REP"; then
    ok "#1032 (F-19): a missing '## Knowledge source' reports its real reader, the declared 'intake' token"
else
    bad "#1032 (F-19): expected 'degraded readers: intake' (rc=$RC): $REP"
fi

# Target isolation: a review-context section in intake-context.md, and the reverse, are off-catalog
build_acme "$TMP/i5" '## Maturity stage'
printf '\n## Knowledge source\nProvider: <plugin>:<provider-agent>\n' >> "$TMP/i5/.claude/second-shift/review-context.md"
ic "$TMP/i5" '# Intake context — Repo

## Stack
Rails.'
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/i5" 2>&1)" || RC=$?
if grep -q 'OFF-CATALOG: "## Knowledge source" in .claude/second-shift/review-context.md' <<<"$OUT" \
   && grep -q 'OFF-CATALOG: "## Stack" in .claude/second-shift/intake-context.md' <<<"$OUT" \
   && grep -q 'degraded readers:.*intake' <<<"$OUT"; then
    ok "#1032: each file's headings are checked against its own sections only"
else
    bad "#1032: a section in the other file should be off-catalog (rc=$RC): $OUT"
fi

# ---- (13) #1033 D-9: the knowledge-base sink is a review-context.md section read by review-lead ----
# review-lead is no effective-registry member, so without its declared `reader:` token its absent
# section would be filtered out of the degraded readers silently (#1032 F-19's failure, one file over).
mkdir -p "$TMP/k1/.claude/second-shift"
printf '# Review context — Repo\n\n## Stack\nRails.\n' > "$TMP/k1/.claude/second-shift/review-context.md"
RC=0; REP="$(bash "$CHECK" --report "$TMP/k1" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'context-coverage: 1/12 catalog sections present; degraded readers: .*review-lead' <<<"$REP"; then
    ok "#1033 D-9: a review-context.md without '## Knowledge-base contributions' names review-lead among the degraded readers"
else
    bad "#1033 D-9: expected review-lead among the degraded readers (rc=$RC): $REP"
fi
printf '\n## Knowledge-base contributions\nTarget: <the knowledge base>\nInclusion test: a fact a newcomer would otherwise ask a teammate for.\n' >> "$TMP/k1/.claude/second-shift/review-context.md"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/k1" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'preflight OK' <<<"$OUT" && ! grep -q 'OFF-CATALOG' <<<"$OUT" && ! grep -q 'degraded readers: .*review-lead' <<<"$OUT"; then
    ok "#1033 D-9: a filled '## Knowledge-base contributions' is a catalog section, and review-lead reads it"
else
    bad "#1033 D-9: a filled sink section should be clean and covered (rc=$RC): $OUT"
fi
mkdir -p "$TMP/k2/.claude/second-shift"
printf '# Review context — Repo\n\n## Knowledge-base contributions\nTODO: name the knowledge base\n' > "$TMP/k2/.claude/second-shift/review-context.md"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/k2" 2>&1)" || RC=$?
if [ "$RC" -ne 0 ] && grep -q 'EMPTY-SECTION: "## Knowledge-base contributions" in .claude/second-shift/review-context.md' <<<"$OUT"; then
    ok "#1033 D-10: a TODO-bodied sink section is absent — RED at --preflight"
else
    bad "#1033 D-10: a TODO-bodied sink section should be EMPTY-SECTION red (rc=$RC): $OUT"
fi

# ---- (14) the skip path must be UNREACHABLE in the monorepo -----------------------------
# Deleting the docs from the working tree cannot prove that: the deletion would also have to
# survive into whatever tree the probe reads. So FABRICATE one — a root carrying the monorepo
# markers and NOT the artifact, with a copy of this directory at exactly the depth the probe
# walks. The copy must hard-FAIL: an rc that is neither 0 nor 77, and no SKIP line at all.
# The inline guard below stops the inner run re-entering this case. It gates a FIXTURE, never
# the skip discriminator, which stays intrinsic.
if [ -z "${SECOND_SHIFT_SELFTEST_FABRICATED_TREE:-}" ]; then
    FAB="$TMP/fab"
    mkdir -p "$FAB/.claude-plugin" "$FAB/plugins/review-toolkit"
    printf '{}\n' > "$FAB/.claude-plugin/marketplace.json"
    cp -R "$HERE" "$FAB/plugins/review-toolkit/scripts"
    FAB_RC=0
    FAB_OUT="$(SECOND_SHIFT_SELFTEST_FABRICATED_TREE=1 \
        bash "$FAB/plugins/review-toolkit/scripts/$(basename "$0")" 2>&1)" || FAB_RC=$?
    if [ "$FAB_RC" -ne 0 ] && [ "$FAB_RC" -ne 77 ] && ! grep -q '^SKIP: ' <<<"$FAB_OUT"; then
        ok "monorepo markers + absent docs still hard-FAILs, never skips (rc=$FAB_RC)"
    else
        bad "monorepo markers + absent docs must hard-FAIL, not skip (rc=$FAB_RC, skip lines: $(printf '%s\n' "$FAB_OUT" | grep -c '^SKIP: '))"
    fi
fi

# ---- (15) qa-context.md: only its own sections, and every one of them optional ------------
qc() {  # qc <root> <qa-context body>
    mkdir -p "$1/.claude/second-shift"; printf '%s\n' "$2" > "$1/.claude/second-shift/qa-context.md"
}
qc "$TMP/q1" '# QA context — Repo

## Sources
Sibling repos: acme/web

## Test Data
Organization: northwind-test

## Targets

## Read-back
TODO: name the helper'
QA=".claude/second-shift/qa-context.md"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/q1" 2>&1)" || RC=$?
if [ "$RC" -eq 1 ] && [ "$(grep -c "^UNKNOWN-SECTION: \"## Test Data\" in $QA" <<<"$OUT")" -eq 1 ] \
   && [ "$(grep -c "^EMPTY-SECTION: \"## Targets\" in $QA" <<<"$OUT")" -eq 1 ] \
   && [ "$(grep -c "^EMPTY-SECTION: \"## Read-back\" in $QA" <<<"$OUT")" -eq 1 ] \
   && [ "$(grep -c -- '-SECTION: ' <<<"$OUT")" -eq 3 ] && ! grep -q 'preflight OK' <<<"$OUT"; then
    ok "qa-context.md: --preflight exits 1 with one line for each unknown heading and each empty section"
else
    bad "qa-context.md: expected exit 1 and three named findings (rc=$RC): $OUT"
fi
RC=0; OUT="$(bash "$CHECK" "$TMP/q1" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q "WARN — UNKNOWN-SECTION: \"## Test Data\" in $QA" <<<"$OUT" \
   && grep -q "WARN — EMPTY-SECTION: \"## Targets\" in $QA" <<<"$OUT"; then
    ok "qa-context.md: without --preflight the same findings are warnings, exit 0"
else
    bad "qa-context.md: expected the findings as warnings and exit 0 (rc=$RC): $OUT"
fi

qc "$TMP/q2" '# QA context — Repo

## Sources
Sibling repos: acme/web'
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/q2" 2>&1)" || RC=$?
REP="$(bash "$CHECK" --report "$TMP/q2" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && grep -q 'preflight OK' <<<"$OUT" && ! grep -qE 'SECTION:|OFF-CATALOG|shakedown|degraded' <<<"$OUT$REP"; then
    ok "qa-context.md: an absent section is no finding and degrades no reader"
else
    bad "qa-context.md: a file with one filled section should be clean (rc=$RC): $OUT $REP"
fi

qc "$TMP/q3" '# QA context — Repo

## Team notes
Kept by the platform team.'
printf 'Team notes\n' > "$TMP/q3/.claude/second-shift/.known-sections"
RC=0; OUT="$(bash "$CHECK" --preflight "$TMP/q3" 2>&1)" || RC=$?
if [ "$RC" -eq 0 ] && ! grep -q 'UNKNOWN-SECTION' <<<"$OUT"; then
    ok "qa-context.md: .known-sections accepts an extra heading"
else
    bad "qa-context.md: a heading in .known-sections should be accepted (rc=$RC): $OUT"
fi

echo ""
if [ "$FAILS" -ne 0 ]; then
    echo "check-review-context-sections-selftest: $FAILS FAILURE(S)"; exit 1
fi
if [ -n "$SKIP_REASON" ]; then
    echo "$SKIP_REASON"
    echo "check-review-context-sections-selftest: ALL PASS apart from the skipped lockstep"
    exit 77
fi
echo "check-review-context-sections-selftest: ALL PASS"
