#!/usr/bin/env bash
# Selftest for check-extensions.sh: known names pass; a typo'd/unknown file fails closed.
set -euo pipefail
# Hermetic hygiene: a verify run exports pipeline seam vars (SECOND_SHIFT_EXTENSION_MANIFEST,
# BRANCH_PREFIX, …) into the test command, and the tools under test honor them as overrides —
# which would clobber this selftest's own fixtures. Unset them so the selftest controls its
# environment regardless of the caller. SECOND_SHIFT_CONFIG left in the list on purpose:
# check-extensions.sh does not read it, and unsetting it is free, whereas leaving it out
# would make a re-introduced override invisible here.
unset SECOND_SHIFT_CONFIG SECOND_SHIFT_REPO_ROOT SECOND_SHIFT_EXTENSION_MANIFEST BRANCH_PREFIX
HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="$HERE/check-extensions.sh"
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# (1) a repo with only known extension files -> clean
mkdir -p "$TMP/good/.claude/second-shift/design-tokens"
: > "$TMP/good/.claude/second-shift/blocker-mutants.md"
: > "$TMP/good/.claude/second-shift/security-rules.md"
: > "$TMP/good/.claude/second-shift/review-context.md"
mkdir -p "$TMP/good/.claude/second-shift/review-context"
: > "$TMP/good/.claude/second-shift/review-context/db-reviewer.md"
: > "$TMP/good/.claude/second-shift/intake-context.md"
: > "$TMP/good/.claude/second-shift/qa-context.md"
: > "$TMP/good/.claude/second-shift/doc-routing.md"
: > "$TMP/good/.claude/second-shift/design-tokens/core-catalog.md"
bash "$CHECK" "$TMP/good" >/dev/null 2>&1 && ok "known extension files -> clean" || bad "known files should pass but failed"

# (2) a typo'd filename -> fail closed with UNKNOWN-EXTENSION
mkdir -p "$TMP/bad/.claude/second-shift"
: > "$TMP/bad/.claude/second-shift/blocker-mutants.md.md"     # typo
if bash "$CHECK" "$TMP/bad" >"$TMP/ext-selftest.out" 2>&1; then
  bad "typo'd file should FAIL but passed"
else
  grep -q "UNKNOWN-EXTENSION:.*blocker-mutants.md.md" "$TMP/ext-selftest.out" && ok "typo'd file -> UNKNOWN-EXTENSION fail closed" \
    || bad "typo failed but without the expected message"
fi

# (3) no .claude/second-shift/ -> clean (nothing to check)
mkdir -p "$TMP/empty"
bash "$CHECK" "$TMP/empty" >/dev/null 2>&1 && ok "no extension dir -> clean" || bad "empty repo should pass"

# (4) a companion-pack/repo-local file declared in .known-extensions -> allowed
mkdir -p "$TMP/pack/.claude/second-shift/api-testing"
: > "$TMP/pack/.claude/second-shift/review-context.md"
: > "$TMP/pack/.claude/second-shift/api-testing/harness.md"
printf 'api-testing/*.md\n' > "$TMP/pack/.claude/second-shift/.known-extensions"
bash "$CHECK" "$TMP/pack" >/dev/null 2>&1 && ok ".known-extensions allowlist -> companion-pack file allowed" \
  || bad "declared companion-pack file should pass but failed"

# (5) same file WITHOUT the allowlist -> fail closed
rm "$TMP/pack/.claude/second-shift/.known-extensions"
bash "$CHECK" "$TMP/pack" >/dev/null 2>&1 && bad "undeclared companion-pack file should FAIL" \
  || ok "undeclared companion-pack file -> fail closed"


# An allowlist that exists but cannot be read is a refusal naming it — never silently ignored, which
# stock bash 3.2 does with a failed `done < file` redirect under set -e (the loop is skipped and the
# scan runs on without the consumer's globs).
mkdir -p "$TMP/noread/.claude/second-shift"
: > "$TMP/noread/.claude/second-shift/blocker-mutants.md.md"
: > "$TMP/noread/.claude/second-shift/.known-extensions"
chmod 000 "$TMP/noread/.claude/second-shift/.known-extensions"
if [[ -r "$TMP/noread/.claude/second-shift/.known-extensions" ]]; then
  echo "  SKIP unreadable allowlist (running as root: chmod 000 does not bar reads)"
else
  rc=0; bash "$CHECK" "$TMP/noread" >"$TMP/noread.out" 2>&1 || rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q "cannot read .*\.known-extensions" "$TMP/noread.out" && ! grep -q "UNKNOWN-EXTENSION" "$TMP/noread.out"; then
    ok "unreadable allowlist -> refusal naming it, no scan"
  else
    bad "unreadable allowlist: rc=$rc, output: $(tr '\n' '|' < "$TMP/noread.out" | cut -c1-200)"
  fi
fi
chmod 600 "$TMP/noread/.claude/second-shift/.known-extensions" 2>/dev/null || true

# A manifest with no entries is a broken install (exit 2), not a crash on an empty array under
# stock bash 3.2's `set -u`.
mkdir -p "$TMP/empty/.claude/second-shift"
: > "$TMP/empty/.claude/second-shift/security-rules.md"
printf '# comments only\n' > "$TMP/empty-manifest.txt"
rc=0; SECOND_SHIFT_EXTENSION_MANIFEST="$TMP/empty-manifest.txt" bash "$CHECK" "$TMP/empty" >"$TMP/empty.out" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q "lists no extension names" "$TMP/empty.out"; then
  ok "empty manifest -> exit 2 naming it"
else
  bad "empty manifest: rc=$rc, output: $(tr '\n' '|' < "$TMP/empty.out" | cut -c1-200)"
fi

if [[ "$FAILS" -gt 0 ]]; then echo "check-extensions selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "check-extensions selftest: all green"
