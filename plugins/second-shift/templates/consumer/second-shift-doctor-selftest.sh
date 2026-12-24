#!/usr/bin/env bash
# second-shift-doctor-selftest.sh — hermetic selftest for the consumer thin-check template.
# Contract: presence check against the version-keyed cache; ALWAYS exit 0; silent when
# healthy; silent (not broken) when jq is absent.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/second-shift-doctor.sh"
FAILS=0
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# lockfile (lock-v1 shape) + fake cache tree
mkdir -p "$TMP/repo/.claude"
cat > "$TMP/repo/.claude/second-shift.lock.json" <<'EOF'
{
  "lockfileVersion": 1,
  "marketplace": { "name": "second-shift", "repo": "manoldonev/second-shift", "ref": "v9.9.0" },
  "plugins": { "dev-pipeline": "2.1.0", "review-toolkit": "2.0.0" },
  "generatedBy": "second-shift:onboard@1.0.0"
}
EOF
CACHE="$TMP/cache"
mkdir -p "$CACHE/dev-pipeline/2.1.0" "$CACHE/review-toolkit/2.0.0"
export SECOND_SHIFT_USER_SETTINGS="$TMP/no-user-settings.json"

echo "second-shift-doctor (thin check) selftest:"

# (a) all cache dirs present → silent, exit 0
out="$(cd "$TMP/repo" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "healthy: exit 0"    "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "healthy: no output" "$([[ -z "$out" ]] && echo 0 || echo 1)"

# (b) one missing → nudge names the plugin, still exit 0
rm -rf "$CACHE/dev-pipeline/2.1.0"
out="$(cd "$TMP/repo" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "missing: exit stays 0"        "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "missing: nudge text"          "$(grep -q "missing your accelerators" <<< "$out" && echo 0 || echo 1)"
check "missing: names the plugin"    "$(grep -q "dev-pipeline" <<< "$out" && echo 0 || echo 1)"

# (e) a plugin the repo settings turn off is an opt-out: no nudge for it
echo '{"enabledPlugins":{"dev-pipeline@second-shift":false}}' > "$TMP/repo/.claude/settings.json"
out="$(cd "$TMP/repo" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "opted out in repo settings: no nudge" "$([[ -z "$out" ]] && echo 0 || echo 1)"
rm "$TMP/repo/.claude/settings.json"
echo '{"enabledPlugins":{"dev-pipeline@second-shift":false}}' > "$SECOND_SHIFT_USER_SETTINGS"
out="$(cd "$TMP/repo" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "opted out in user settings: no nudge" "$([[ -z "$out" ]] && echo 0 || echo 1)"
rm "$SECOND_SHIFT_USER_SETTINGS"

# (f) a plugin the marketplace no longer ships: one line with the lockfile step, never a missing install
mkdir -p "$TMP/repo-retired/.claude"
jq '.plugins["audit-toolkit"] = "1.0.0"' "$TMP/repo/.claude/second-shift.lock.json" > "$TMP/repo-retired/.claude/second-shift.lock.json"
mkdir -p "$CACHE/dev-pipeline/2.1.0"
out="$(cd "$TMP/repo-retired" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "retired: exit stays 0"                "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "retired: one line, the lockfile step" "$([[ "$out" == 'second-shift: audit-toolkit is retired: the marketplace no longer ships it. Delete its line from .claude/second-shift.lock.json' ]] && echo 0 || echo 1)"
rm -rf "$CACHE/dev-pipeline/2.1.0"
out="$(cd "$TMP/repo-retired" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"
check "retired: another missing plugin is still named, alone" "$(grep -qF 'accelerators — dev-pipeline not installed' <<< "$out" && echo 0 || echo 1)"

# (g) the plugin cache and the user settings come from the directories that Claude Code uses
ALT="$TMP/alt-home"; ROOT="$TMP/plugins-root"; mkdir -p "$TMP/empty-home"
located() { (cd "$TMP/repo" && env -u SECOND_SHIFT_CACHE_DIR -u SECOND_SHIFT_USER_SETTINGS -u CLAUDE_CONFIG_DIR -u CLAUDE_CODE_PLUGIN_CACHE_DIR HOME="$TMP/empty-home" "$@" bash "$TOOL"); }
mkdir -p "$ALT/plugins/cache/second-shift/dev-pipeline/2.1.0" "$ALT/plugins/cache/second-shift/review-toolkit/2.0.0"
check "nothing under HOME: the nudge fires" "$(grep -q 'dev-pipeline review-toolkit' <<< "$(located)" && echo 0 || echo 1)"
check "CLAUDE_CONFIG_DIR: its plugin cache is read" "$([[ -z "$(located CLAUDE_CONFIG_DIR="$ALT")" ]] && echo 0 || echo 1)"
rm -rf "$ALT/plugins/cache/second-shift/dev-pipeline"
echo '{"enabledPlugins":{"dev-pipeline@second-shift":false}}' > "$ALT/settings.json"
check "CLAUDE_CONFIG_DIR: its user settings are read" "$([[ -z "$(located CLAUDE_CONFIG_DIR="$ALT")" ]] && echo 0 || echo 1)"
rm "$ALT/settings.json"
mkdir -p "$ROOT/cache/second-shift/dev-pipeline/2.1.0" "$ROOT/cache/second-shift/review-toolkit/2.0.0"
check "CLAUDE_CODE_PLUGIN_CACHE_DIR: names the plugins directory, over CLAUDE_CONFIG_DIR" "$([[ -z "$(located CLAUDE_CONFIG_DIR="$ALT" CLAUDE_CODE_PLUGIN_CACHE_DIR="$ROOT")" ]] && echo 0 || echo 1)"
check "SECOND_SHIFT_CACHE_DIR: wins over both" "$(grep -q 'dev-pipeline review-toolkit' <<< "$(located CLAUDE_CONFIG_DIR="$ALT" CLAUDE_CODE_PLUGIN_CACHE_DIR="$ROOT" SECOND_SHIFT_CACHE_DIR="$TMP/no-cache")" && echo 0 || echo 1)"

# (d) "latest" lockfile (canary form): any cached version satisfies the check
mkdir -p "$TMP/repo-latest/.claude" "$CACHE/review-toolkit/2.0.0"
cat > "$TMP/repo-latest/.claude/second-shift.lock.json" <<'EOF'
{
  "lockfileVersion": 1,
  "marketplace": { "name": "second-shift", "repo": "manoldonev/second-shift", "ref": "main" },
  "plugins": { "dev-pipeline": "latest", "review-toolkit": "latest" },
  "generatedBy": "second-shift:onboard@1.2.0"
}
EOF
mkdir -p "$CACHE/dev-pipeline/3.4.5"   # ANY version dir counts for "latest"
out="$(cd "$TMP/repo-latest" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "latest: exit 0"          "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "latest: silent when any version cached" "$([[ -z "$out" ]] && echo 0 || echo 1)"
rm -rf "$CACHE/dev-pipeline"           # plugin dir gone entirely → nudge fires
out="$(cd "$TMP/repo-latest" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "latest: missing plugin dir nudges" "$(grep -q "dev-pipeline" <<< "$out" && echo 0 || echo 1)"
check "latest: still exit 0"    "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"

# (c) no jq on PATH → silent exit 0 (SessionStart must never break a session)
mkdir -p "$TMP/bin"
for b in bash sh dirname basename cat grep; do
  p="$(command -v "$b" 2>/dev/null)" && ln -s "$p" "$TMP/bin/$b" 2>/dev/null || true
done
out="$(cd "$TMP/repo" && SECOND_SHIFT_CACHE_DIR="$CACHE" PATH="$TMP/bin" bash "$TOOL")"; rc=$?
check "no jq: exit 0"    "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "no jq: silent"    "$([[ -z "$out" ]] && echo 0 || echo 1)"

# (e) branch-prefix nudge: a lane repo with a committed config and no per-engineer file names the
#     team prefix and how to override it; the file's presence silences it, unless it is not gitignored
mkdir -p "$CACHE/dev-pipeline/2.1.0"
B="$TMP/repo-bp"; mkdir -p "$B/.claude"; cp "$TMP/repo/.claude/second-shift.lock.json" "$B/.claude/"
printf '{"tracker":{"type":"github","branchPrefix":"claude/"}}\n' > "$B/.claude/second-shift.config.json"
git -C "$B" init -q
out="$(cd "$B" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"; rc=$?
check "prefix: exit 0"                          "$([[ "$rc" -eq 0 ]] && echo 0 || echo 1)"
check "prefix: names the team prefix"           "$(grep -q "'claude/<ticket>'" <<< "$out" && echo 0 || echo 1)"
check "prefix: says where the override goes"    "$(grep -q 'second-shift.config.local.json' <<< "$out" && echo 0 || echo 1)"
printf '{ "tracker": { "branchPrefix": "jdoe/" } }\n' > "$B/.claude/second-shift.config.local.json"
out="$(cd "$B" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"
check "prefix: an unignored override is flagged" "$(grep -q 'not gitignored' <<< "$out" && echo 0 || echo 1)"
printf '.claude/second-shift.config.local.json\n' > "$B/.gitignore"
out="$(cd "$B" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"
check "prefix: an ignored override is silent"   "$([[ -z "$out" ]] && echo 0 || echo 1)"
jq '.plugins |= del(."dev-pipeline")' "$TMP/repo/.claude/second-shift.lock.json" > "$B/.claude/second-shift.lock.json"
rm "$B/.claude/second-shift.config.local.json"
out="$(cd "$B" && SECOND_SHIFT_CACHE_DIR="$CACHE" bash "$TOOL")"
check "prefix: no nudge without dev-pipeline"   "$([[ -z "$out" ]] && echo 0 || echo 1)"

# The marketplace repo consumes itself through a committed copy of this template; installed, the
# suite has no such copy beside it and the comparison does not apply.
CANARY_COPY="$HERE/../../../../.claude/tools/second-shift-doctor.sh"
if [[ -f "$HERE/../../../../.claude-plugin/marketplace.json" && -f "$CANARY_COPY" ]]; then
  check "canary copy matches the template" "$(cmp -s "$CANARY_COPY" "$TOOL" && echo 0 || echo 1)"
fi

if [[ "$FAILS" -gt 0 ]]; then echo "second-shift-doctor selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "second-shift-doctor selftest: all green"
