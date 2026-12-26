#!/usr/bin/env bash
# second-shift thin check — committed into this repo by /second-shift:onboard.
# Presence-verification ONLY (the sanctioned no-vendoring exception): tells a fresh
# clone that the toolkit isn't installed yet. Friendly nudge; never blocks; exit 0 always.
# Wired as a SessionStart hook in .claude/settings.json — project hooks run even when
# plugins aren't installed, which makes this the only channel that reaches someone
# who skipped the trust prompt.
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
# Despite its name, CLAUDE_CODE_PLUGIN_CACHE_DIR is the plugins root, not the cache/ under it.
CACHE="${SECOND_SHIFT_CACHE_DIR:-${CLAUDE_CODE_PLUGIN_CACHE_DIR:-$CLAUDE_HOME/plugins}/cache/second-shift}"
LOCK="${1:-.claude/second-shift.lock.json}"
command -v jq >/dev/null 2>&1 || exit 0
[ -f "$LOCK" ] || exit 0
missing=""
# A plugin the repo, local or user settings turn off is an opt-out, not a missing install.
USER_SETTINGS="${SECOND_SHIFT_USER_SETTINGS:-$CLAUDE_HOME/settings.json}"
opted=" $(for f in "$(dirname "$LOCK")/settings.json" "$(dirname "$LOCK")/settings.local.json" "$USER_SETTINGS"; do
  [ -f "$f" ] && jq -r '(.enabledPlugins // {}) | to_entries[] | select(.value == false and (.key | endswith("@second-shift"))) | .key | sub("@second-shift$"; "")' "$f" 2>/dev/null
done | tr '\n' ' ')"
while IFS='	' read -r p v; do
  [ -n "$p" ] || continue
  case "$opted" in *" $p "*) continue ;; esac
  # "latest" (canary lockfile): any installed version counts — check the plugin dir only.
  if [ "$v" = "latest" ]; then
    [ -d "$CACHE/$p" ] || missing="$missing $p"
  else
    [ -d "$CACHE/$p/$v" ] || missing="$missing $p"
  fi
done <<EOF
$(jq -r '.plugins | to_entries[] | "\(.key)\t\(.value)"' "$LOCK" 2>/dev/null)
EOF
if [ -n "$missing" ]; then
  echo "second-shift: you're missing your accelerators —$missing not installed at the pinned version(s)."
  echo "second-shift: fix: claude plugin install <plugin>@second-shift  (user scope; then restart the session)"
  echo "second-shift: full diagnosis: /second-shift:doctor"
fi
# The branch namespace is the one personal setting: the committed tracker.branchPrefix is the team's,
# and each engineer may put their own in a gitignored .claude/second-shift.config.local.json. Only a repo
# that runs the lane (dev-pipeline pinned) branches anything, so only there is this worth saying.
CONFIG=".claude/second-shift.config.json"; LOCAL=".claude/second-shift.config.local.json"
if [ -f "$CONFIG" ] && jq -e '.plugins | has("dev-pipeline")' "$LOCK" >/dev/null 2>&1; then
  if [ ! -f "$LOCAL" ]; then
    team="$(jq -r '.tracker.branchPrefix // empty' "$CONFIG" 2>/dev/null)"
    if [ -n "$team" ]; then echo "second-shift: your runs branch as '$team<ticket>' — the team's prefix. For your own:"
    else echo "second-shift: no branch prefix is set, so a run stops with env-branch-prefix. Set the team's tracker.branchPrefix in $CONFIG, or your own:"; fi
    echo "second-shift:   echo '{ \"tracker\": { \"branchPrefix\": \"<you>/\" } }' > $LOCAL   (and gitignore it)"
    [ -z "$team" ] || echo "second-shift:   to keep the team's and silence this note, put {} in that file instead"
  elif command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1 && ! git check-ignore -q "$LOCAL"; then
    echo "second-shift: $LOCAL is not gitignored — add it to .gitignore (or .git/info/exclude) so it is never committed"
  fi
fi
exit 0
