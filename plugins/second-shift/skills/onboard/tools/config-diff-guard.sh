#!/usr/bin/env bash
# config-diff-guard.sh — refuse to let a RE-onboard silently destroy an existing config value.
#
# /second-shift:onboard Step 0 promises diff mode against the existing config, and Step 3's key
# contract used to override it unconditionally: `testFile` and `unitTestScope` (both since
# retired outright) were emitted ALWAYS as explicit null. Those were exactly the keys a
# human set when adopting the mutation gate, so a re-onboard reverted the adoption — and
# `unitTestScope: null` was a legal "no mutation surface", so the run printed `gate OFF`,
# `config-lint` passed, and the gate stayed off for months. The incident's lesson outlives its
# keys: this guard is the mechanical backstop protecting EVERY existing value, so a prose
# intent cannot be overridden by prose a second time.
#
# There is no discriminator for "human-authored" — detection emits nothing for the two keys the
# evidence names, and for keys it DOES produce, an existing value is indistinguishable from a
# prior run's detected one (the emitted config is pure JSON with all provenance stripped). So the
# provenance framing is dropped: EVERY existing non-null value is protected. A value the draft
# reproduces identically yields no delta, so the extra generality costs nothing.
#
# Onboard-only by construction. /second-shift:doctor never rewrites a config, so it has no draft
# to compare and nothing to destroy; it keeps calling config-grill.sh alone.
#
# Usage: config-diff-guard.sh <existing-config.json> <draft-config.json> [--ack <path>]...
# Output: ONE JSON document on stdout —
#         { deltas: [...], acknowledged: [...], unmatchedAcks: [...], retired: [...] }
# Exit:  0 always when it ran (deltas are DATA, not a crash) · 3 usage/IO error
#
# Takes no repo root and reads no tree: pure document comparison. Read-only, no network,
# bash-3.2 safe.
#
# A dotted `path` is ambiguous for a config key containing a literal `.`. Stated, not escaped:
# repo ids come from a package.json short name or a directory basename, both dot-free in
# practice, and any escaping scheme would have to be typed back correctly into `--ack` by the
# caller to buy anything.
#
# An older config carries keys version 3 removed (`topology`, `gates`, `stageParams`,
# `grillWaivers`, `commands.<id>.lintAutofixes`, `tracker.bot`, `reviewers.default`,
# `paths.pipelineStateDir`, `paths.runtimeData`, `run`, `design.liveRender.tolerancePx`,
# `design.liveRender.cwd`). The draft cannot keep them — config-lint rejects each — so their leaves are listed in `retired[]` instead of
# `deltas[]`: shown to the human, never blocking, nothing to ack. The one key that MOVED rather
# than left, `stageParams.webComponentGlobs`, is compared against the draft's
# `reviewers.webComponentGlobs`, so a migration that drops its value is still a delta.
set -uo pipefail

usage() {
  echo "usage: config-diff-guard.sh <existing-config.json> <draft-config.json> [--ack <path>]..." >&2
  exit 3
}

EXISTING=""
DRAFT=""
ACKS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --ack)
      shift
      [[ $# -gt 0 ]] || { echo "config-diff-guard: --ack needs a config path" >&2; usage; }
      ACKS+=("$1"); shift ;;
    # No `--` end-of-options arm: implementing GNU semantics here would buy nothing (both
    # positionals are temp-file paths chosen by the caller, never `-`-leading) and an arm that
    # merely consumes the token advertises a terminator that does not terminate. `--` is an
    # unknown option, and says so. (The `--` further down is jq's terminator, not this one's — an
    # `--ack` VALUE may well be `-`-leading, because the caller does not choose it.)
    -*) echo "config-diff-guard: unknown option: $1" >&2; usage ;;
    *)
      if [[ -z "$EXISTING" ]]; then EXISTING="$1"
      elif [[ -z "$DRAFT" ]]; then DRAFT="$1"
      else echo "config-diff-guard: unexpected extra argument: $1" >&2; usage
      fi
      shift ;;
  esac
done
[[ -n "$EXISTING" && -n "$DRAFT" ]] || usage

# An unreadable EXISTING config is an error, never a silent skip: diff mode is impossible against
# a document Step 0 could not load, and skipping would disable the guard exactly when the config
# is already damaged.
#
# The shape check is SLURPED — `jq -e 'type == "object"' file` reports the status of jq's LAST
# output, so a file holding a JSON *stream* (`[1,2]` then `{...}`) passes it outright, and the
# `--slurpfile … | .[0]` read below would then walk only document one while the rest of the file
# went unprotected. That is a damaged config getting the silent skip this guard exists to refuse.
# `jq -se 'length == 1 and …'` reads the whole file before deciding, so a doubled write or a
# botched conflict resolution is an error rather than a partial comparison.
for f in "$EXISTING" "$DRAFT"; do
  [[ -f "$f" ]] || { echo "config-diff-guard: no such file: $f" >&2; exit 3; }
  jq empty "$f" 2>/dev/null || { echo "config-diff-guard: not valid JSON: $f" >&2; exit 3; }
  jq -se 'length == 1 and (.[0] | type == "object")' "$f" >/dev/null 2>&1 \
    || { echo "config-diff-guard: not a single JSON object: $f" >&2; exit 3; }
done

# `--args` carries the array across verbatim. Joining on newlines and re-splitting would lose the
# boundaries that must be exact: one `--ack` carrying an embedded newline would become two acks, and
# `--ack ""` would vanish without ever reaching unmatchedAcks[]. The empty-array branch is for
# bash 3.2, where `"${ACKS[@]}"` on an empty array trips `set -u`.
#
# The `--` is load-bearing: `--args` fixes value BOUNDARIES, not value INTERPRETATION. Without it
# jq parses a `-`-leading ack as one of its OWN options — `jq --args "-n"` yields `[]` — so that
# ack is neither suppressed nor reported in unmatchedAcks[]; it disappears, which is the same
# silent-drop class the newline round-trip had. Only the terminator makes every remaining word
# positional. The status is checked for the reason the comparison below captures its output: a jq
# that died leaves ACKS_JSON empty, an empty `--argjson` then kills the MAIN filter, and the one
# guard-authored line the operator sees would name the wrong subsystem.
if [[ "${#ACKS[@]}" -eq 0 ]]; then
  ACKS_JSON='[]'
else
  ACKS_JSON="$(jq -nc '$ARGS.positional' --args -- "${ACKS[@]}")" \
    || { echo "config-diff-guard: could not marshal --ack values" >&2; exit 3; }
fi

# The walk: descend objects, treat an ARRAY as a leaf compared whole.
# commands.<id>.lanes, extraLanes and reviewers.add are arrays of objects, so
# index-level paths would report a cascade of shifted elements on a single insertion — noise that
# trains the reader to acknowledge blindly.
#
# An existing `null` leaf is skipped: there is nothing there to destroy. Its limit, stated where a
# reader looks for it rather than left to be discovered: the guard reports subtrees only through
# their leaves, so a subtree whose leaves are ALL null — a `commands.<id>` with every lane unset —
# is deletable wholesale with zero deltas. Every leaf under it is individually nothing.
#
# `$schema` and `configVersion` are excluded. Step 4 rewrites both on every run (the pinned ref,
# the current version), so a pin upgrade or a version migration would otherwise fire a delta
# every single time.
#
# A draft value of `null` is `removed`, not `changed`: the key survives and the value does not,
# which IS the motivating evidence. Draft-only paths are never reported — an addition destroys
# nothing — which is why the walk is over the existing document.
#
# The result is captured rather than streamed: a filter that died would otherwise print nothing,
# and nothing reads as "no deltas" to a caller that only sees stdout and an exit status. Validation
# above makes this near-unreachable — but "the comparison did not run" must never be spelled the
# same way as "the comparison found nothing", which is the same fail-open family the slurped shape
# check closes.
OUT="$(jq -n \
  --slurpfile existing "$EXISTING" \
  --slurpfile draft "$DRAFT" \
  --argjson acks "$ACKS_JSON" '
  def leafpaths($p):
    if type == "object"
    then [ to_entries[] | .key as $k | (.value | leafpaths($p + [$k])) ] | add // []
    else [$p] end;
  def dget($doc; $p): (try ($doc | getpath($p)) catch null);
  def moved($p): if $p == ["stageParams","webComponentGlobs"] then ["reviewers","webComponentGlobs"] else $p end;
  def retired($p):
    ($p != ["stageParams","webComponentGlobs"])
    and (($p[0] | IN("topology","gates","stageParams","grillWaivers","run"))
         or ($p[0] == "commands" and ($p | length) >= 3 and $p[2] == "lintAutofixes")
         or $p[0:2] == ["tracker","bot"]
         or $p[0:2] == ["reviewers","default"]
         or $p[0:2] == ["paths","pipelineStateDir"]
         or $p[0:2] == ["paths","runtimeData"]
         or $p[0:3] == ["design","liveRender","tolerancePx"]
         or $p[0:3] == ["design","liveRender","cwd"]);

  ($existing[0]) as $E | ($draft[0]) as $D
  | [ ($E | leafpaths([]))[]
      | select(. != ["$schema"] and . != ["configVersion"])
      | . as $p
      | select(retired($p) and ($E | getpath($p)) != null)
      | join(".") ] as $retired
  | [ ($E | leafpaths([]))[]
      | select(. != ["$schema"] and . != ["configVersion"])
      | select(retired(.) | not)
      | . as $p
      | moved($p) as $t
      | ($E | getpath($p)) as $ev
      | select($ev != null)
      | (dget($D; $t)) as $dv
      | (if ($t | length) == 0 then "absent"
         else (dget($D; $t[0:-1])) as $par
              | if ($par | type) == "object" and ($par | has($t[-1]))
                then "present" else "absent" end
         end) as $pres
      | if $dv == null then
          { path: ($p | join(".")), at: ($t | join(".")), kind: "removed", existing: $ev, draft: null,
            state: (if $pres == "absent" then "absent" else "null" end) }
        elif $dv != $ev then
          { path: ($p | join(".")), at: ($t | join(".")), kind: "changed", existing: $ev, draft: $dv, state: "differs" }
        else empty end ]
  | map(. + {
      evidence: (
        (if .at != .path then "\(.path) moved to \(.at) in configVersion 3. " else "" end)
        + if .kind == "removed" then
          "\(.path) is \(.existing | tojson) in the committed config, and the draft "
          + (if .at != .path then "carries no \(.at)."
             elif .state == "absent" then "omits the key entirely." else "sets it to null." end)
        else
          "\(.path) is \(.existing | tojson) in the committed config, and the draft would change "
          + (if .at != .path then "\(.at)" else "it" end) + " to \(.draft | tojson)."
        end),
      proposal: (
        (if .at != .path then "Carry the value into \(.at)" else "Restore \(.path)" end) + " in the draft, or — if this "
        + (if .kind == "removed" then "removal" else "change" end)
        + " is what the human intends — confirm it and re-run with --ack \(.path). "
        + "The acknowledgment is per-run and writes nothing, so the same value is protected again on the next re-onboard.")
    } | del(.state, .at))
  | . as $d
  | ([$d[] | .path]) as $paths
  | { deltas:        [ $d[] | . as $x | select(($acks | index($x.path)) == null) ],
      acknowledged:  [ $d[] | .path | . as $p | select(($acks | index($p)) != null) ],
      unmatchedAcks: [ $acks[] | . as $a | select(($paths | index($a)) == null) ],
      retired:       $retired }
')" || { echo "config-diff-guard: comparison failed" >&2; exit 3; }
printf '%s\n' "$OUT"
exit 0
