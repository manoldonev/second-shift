#!/usr/bin/env bash
# config-grill-selftest.sh — behavioral selftest for config-grill.sh.
#
# Hermetic: every case builds a throwaway git work tree under mktemp (git ls-files reads the
# INDEX, so `git add` with no commit is enough) plus a config file, and asserts on the JSON
# envelope. No network, no plugin cache, no `claude` binary.
#
# What each case guards is stated at the case, not here. The through-line: a finding must fire
# on a real gap and must NOT fire on a repo where the key is fine — a checker that only ever
# fires is as useless as one that never does.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GRILL="$HERE/config-grill.sh"
FAILS=0
export DETECT_SKIP_COREPACK=1
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
OUT=""; RC=0

mkrepo() { # $1 label, $2.. tracked file paths → prints the root
  local root="$TMP/$1"; shift
  mkdir -p "$root"
  git -c init.defaultBranch=main init -q "$root" >/dev/null 2>&1
  git -C "$root" config user.email selftest@example.invalid
  git -C "$root" config user.name selftest
  local f
  for f in "$@"; do
    mkdir -p "$root/$(dirname "$f")"
    : > "$root/$f"
    git -C "$root" add -- "$f" >/dev/null 2>&1
  done
  printf '%s' "$root"
}

run_grill() { # $1 root, $2 config path
  RC=0
  OUT="$(bash "$GRILL" "$1" "$2" 2>/dev/null)" || RC=$?
}

_hit() { jq -r --arg i "$1" '.findings[] | select(.id==$i) | .evidence + " ⟂ " + .proposal' <<< "$OUT"; }
_ids() { jq -r '.findings[].id' <<< "$OUT" | tr '\n' ' '; }
_nids() { jq -r '.notEvaluated[].id' <<< "$OUT" | tr '\n' ' '; }

expect_finding() { # $1 label, $2 id, $3.. substrings that must appear in evidence+proposal
  local label="$1" id="$2"; shift 2
  local got s; got="$(_hit "$id")"
  if [[ -z "$got" ]]; then check "$label (no finding '$id'; got: $(_ids))" 1; return; fi
  for s in "$@"; do
    if ! grep -qF -- "$s" <<< "$got"; then check "$label (finding '$id' missing '$s')" 1; echo "      $got"; return; fi
  done
  check "$label" 0
}
expect_no_finding() { # $1 label, $2 id
  if [[ -z "$(_hit "$2")" ]]; then check "$1" 0; else check "$1 (unexpected finding '$2')" 1; echo "      $(_hit "$2")"; fi
}
expect_noteval() { # $1 label, $2 id, $3 (optional) substring in reason
  local got; got="$(jq -r --arg i "$2" '.notEvaluated[] | select(.id==$i) | .reason' <<< "$OUT")"
  if [[ -z "$got" ]]; then check "$1 (no notEvaluated '$2'; got: $(_nids))" 1; return; fi
  if [[ -n "${3:-}" ]] && ! grep -qF -- "$3" <<< "$got"; then check "$1 (reason missing '$3')" 1; echo "      $got"; return; fi
  check "$1" 0
}

cfg() { # $1 path ← stdin
  cat > "$1"
}
STD_HEAD='"configVersion": 3, "tracker": {"type":"github"}'

echo "config-grill selftest:"

# --- AC-2/AC-3: trigger 2, webComponentGlobs -----------------------------------------------
# An absent key resolves to the repo-wide default (#1076 AC-7), so it fires only where the repo's
# components carry an extension the default does not list: here an Angular tree of .html + .ts.
# The RESOLVED DEFAULT must be quoted (never the schema default, which nothing injects), and a
# detected alternative must be offered with its own count.
R="$(mkrepo t2-web-default src/app/app.component.html src/app/app.component.ts README.md)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$R" "$R/c.json"
expect_finding "t2 webComponentGlobs: absent key, default matches nothing" \
  T2.webComponentGlobs "unset; resolved default" "(**/*.{tsx,jsx,vue,svelte,css,scss,less})" \
  "matches 0 of the repo's tracked files" "src/app/**/*.{html,ts}" "matches 2 tracked file(s)"
check "t2 exits 0 with findings present (rc=$RC)" "$([[ "$RC" -eq 0 ]] && echo 0 || echo 1)"

# #1076 AC-7: the default is repo-wide. The motivating case B: a repo whose FE lives under src/
# and that never set the key. The old apps/web default matched nothing there and un-routed a11y
# and the whole design-fidelity dimension; the absent key now covers it. One repo PER extension,
# each component nested where no shipped candidate reaches it, so dropping any one extension from
# the default fails exactly its own case.
for ext in tsx jsx vue svelte css scss less; do
  RDF="$(mkrepo "t2-default-$ext" "packages/ui/src/widget.$ext" README.md)"
  cfg "$RDF/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
  run_grill "$RDF" "$RDF/c.json"
  expect_no_finding "t2 webComponentGlobs: absent key, the default covers a nested .$ext" T2.webComponentGlobs
done
RDF="$(mkrepo t2-default-src src/App.tsx src/Button.tsx README.md)"
cfg "$RDF/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$RDF" "$RDF/c.json"
expect_no_finding "t2 webComponentGlobs: absent key, a src/ React tree is covered" T2.webComponentGlobs

# A hand-set value that matches nothing is the SAME defect (case C's lesson: an adopted value
# can itself be broken), so setting the key wrongly must not silence the check.
cfg "$R/set.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": ["packages/ui/**/*.vue"]} }
EOF
run_grill "$R" "$R/set.json"
expect_finding "t2 webComponentGlobs: hand-set value matching nothing still fires" \
  T2.webComponentGlobs "configured value" "packages/ui/**/*.vue"
# The key lives under reviewers now. A leftover stageParams copy — even one that matches — is
# not what review-lead reads, so it must not silence the check; the matching reviewers copy must.
cfg "$R/leftover.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "stageParams": {"webComponentGlobs": ["src/app/**/*.html"]} }
EOF
run_grill "$R" "$R/leftover.json"
expect_finding "t2 webComponentGlobs: a leftover stageParams value is not read" \
  T2.webComponentGlobs "reviewers.webComponentGlobs — unset; resolved default"
cfg "$R/moved.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": ["src/app/**/*.html"]} }
EOF
run_grill "$R" "$R/moved.json"
expect_no_finding "t2 webComponentGlobs: reviewers.webComponentGlobs matching → silent" T2.webComponentGlobs

# An explicit [] is a declaration, not an omission (#1076 follow-up D-22): the repo says it has
# no web-component surface, review-lead routes neither reviewer on an unarmed diff, and the grill
# has nothing to propose. It lands in notEvaluated[] whether or not the tree holds a UI file —
# the UI-present shape is the one that used to read as "unset" and silently take the default.
RE="$(mkrepo t2-empty-ui src/App.tsx README.md)"
cfg "$RE/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": []} }
EOF
run_grill "$RE" "$RE/c.json"
expect_no_finding "t2 webComponentGlobs: explicit [] is a declared no-surface, not a finding" T2.webComponentGlobs
expect_noteval "t2 webComponentGlobs: explicit [] with a UI file lands in notEvaluated" T2.webComponentGlobs "set to []"
RE2="$(mkrepo t2-empty-noui README.md)"
cfg "$RE2/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": []} }
EOF
run_grill "$RE2" "$RE2/c.json"
expect_noteval "t2 webComponentGlobs: explicit [] with no UI file lands in notEvaluated as declared" T2.webComponentGlobs "set to []"

# The negative half. Without it the check could be a constant-true and still pass everything
# above.
R2="$(mkrepo t2-web-match apps/web/App.tsx apps/web/src/app/Page.tsx)"
cfg "$R2/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$R2" "$R2/c.json"
expect_no_finding "t2 webComponentGlobs: default matches → silent" T2.webComponentGlobs

# No candidate matches either → the finding STILL fires and says so, rather than going quiet
# because the tool could not think of a value. The tree has to carry a real component somewhere
# no candidate reaches, with an extension the default does not list: this is the arm the
# applicability probe sits next to, so a probe that over-reached would silence exactly this case.
R3B="$(mkrepo t2-web-nocand pkg/ui/Widget.astro docs/guide.md)"
cfg "$R3B/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$R3B" "$R3B/c.json"
expect_finding "t2 webComponentGlobs: no candidate detected → fires and says so" \
  T2.webComponentGlobs "no candidate from the shipped list matched"
# A multi-valued key renders EVERY glob, comma-joined — not just the last one. A consumer acts
# on the glob list in the evidence line, so a join that silently drops all but one turns the
# diagnostic into a wrong instruction. With the triggerGlobs row deleted, webComponentGlobs is
# the only multi-valued row left, so this is the one place join_c meets more than one element.
cfg "$R3B/multi.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": ["apps/web/**/*.css", "apps/legacy/**/*.vue"]} }
EOF
run_grill "$R3B" "$R3B/multi.json"
expect_finding "t2 webComponentGlobs: every configured glob is rendered, comma-joined" \
  T2.webComponentGlobs "(apps/web/**/*.css, apps/legacy/**/*.vue)"

# --- the applicability probe: a repo that renders nothing ----------------------------------
# A shell/CLI/library consumer has no rendering surface at all, so the absent glob is a
# measured fact, not an omission. It must land in notEvaluated[] — no proposal — rather than a
# finding that asks for a value the repo cannot have.
R3="$(mkrepo t2-renders-nothing docs/guide.md scripts/build.sh)"
cfg "$R3/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$R3" "$R3/c.json"
expect_noteval "probe: webComponentGlobs not evaluated on a repo that renders nothing" \
  T2.webComponentGlobs "applicability probe"
expect_no_finding "probe: webComponentGlobs emits no finding there" T2.webComponentGlobs
check "probe: exits 0 (rc=$RC)" "$([[ "$RC" -eq 0 ]] && echo 0 || echo 1)"

# The probe list is an allowlist, and an allowlist reviewed as prose reads as a single rule — a
# member nothing exercises can be dropped in a later edit with every case still green. One repo
# PER member, so removing any one extension fails exactly its own case. Each file sits at the
# root, where neither the configured value nor any shipped candidate reaches it: the finding
# that fires is therefore the probe holding the check open, not a candidate rescuing it. The key
# is SET because the repo-wide default already covers most members, and a glob that matches is
# applicable by demonstration — it never consults the probe.
for ext in tsx jsx vue svelte astro html css scss sass less; do
  RPB="$(mkrepo "probe-$ext" "widget.$ext")"
  cfg "$RPB/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "reviewers": {"webComponentGlobs": ["packages/ui/**/*.vue"]} }
EOF
  run_grill "$RPB" "$RPB/c.json"
  expect_finding "probe member .$ext holds the web checks open" \
    T2.webComponentGlobs "matches 0 of the repo's tracked files"
done
# ...and the two deliberate EXCLUSIONS, which are why the probe is extension-shaped rather than
# "any source file": counting .ts/.js would keep it open for every TypeScript repo, i.e. for the
# exact shape it exists to convert. Dropping them from the exclusion set fails here.
for ext in ts js; do
  RPX="$(mkrepo "probe-not-$ext" "app.$ext")"
  cfg "$RPX/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
  run_grill "$RPX" "$RPX/c.json"
  expect_noteval "probe non-member .$ext does not hold the web checks open" \
    T2.webComponentGlobs "applicability probe"
  expect_no_finding "probe non-member .$ext emits no finding" T2.webComponentGlobs
done

# --- AC-4: the deleted ids are GONE from every envelope array -------------------------------
# Deleted outright, not merely silenced: each id's subject key has left the config. This fixture
# deliberately KEEPS the retired keys — it replays the exact shape that made every id fire
# before (a hand-set triggerGlobs and a formatGlob matching nothing, plus a unitTestScope with a
# null testFile), so a re-introduction lands here rather than nowhere. The grill runs on drafts
# pre-lint, so the schema retirement does not blank the probe. Checked across both arrays:
# re-appearing as a notEvaluated entry is the same regression wearing a different severity.
cfg "$R/deleted.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"unitTestScope":"src/**","testFile":null}},
  "stageParams": {"visualCapture": {"triggerGlobs": ["apps/web/**/*.css"]}, "formatGlob": "*.{rs,toml}"} }
EOF
run_grill "$R" "$R/deleted.json"
for gone in T2.visualCaptureTriggerGlobs T4.testfile-plumbing.app T2.formatGlob; do
  if [[ -z "$(jq -r --arg i "$gone" \
       '(.findings + .notEvaluated)[] | select(.id==$i) | .id' <<< "$OUT")" ]]; then
    check "deleted id emits nothing anywhere in the envelope: $gone" 0
  else
    check "deleted id came back: $gone" 1
  fi
done

# --- AC-2: the DROPPED rows are dropped, not silently implemented --------------------------
# planFilePattern names a file the run CREATES and paths.* name dirs a fresh repo lacks, so a
# "zero matches" rule on them would fire universally. Nothing may emit a finding for them.
cfg "$R3/dropped.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "paths": {"plansDir": "docs/plans", "pipelineStateDir": ".claude/pipeline-state"},
  "stageParams": {"planFilePattern": "{plansDir}/plan-{issueKey}.md",
                  "inertPattern": "(\\\\.md\$)"} }
EOF
run_grill "$R3" "$R3/dropped.json"
for dropped in T2.planFilePattern T2.plansDir T2.pipelineStateDir T2.inertPattern; do
  expect_no_finding "t2 dropped row stays dropped: $dropped" "$dropped"
done

# --- AC-4: trigger 4, design.liverender -----------------------------------------------------
R6="$(mkrepo t4 apps/web/App.tsx apps/web/src/app/P.tsx a.ts)"

cfg "$R6/design-bare.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}}, "design": {"provider": "figma"} }
EOF
run_grill "$R6" "$R6/design-bare.json"
expect_finding "t4 design.provider set + liveRender absent" T4.design-liverender "figma" "smokeCommand" "storageState?"
cfg "$R6/design-armed.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "design": {"provider": "figma", "liveRender": {"command": "yarn render:verify --route {route} --out {out}"}} }
EOF
run_grill "$R6" "$R6/design-armed.json"
expect_no_finding "t4 design armed with liveRender → silent" T4.design-liverender
if [[ -z "$(jq -r '.notEvaluated[] | select(.id == "T4.readyprobe-without-servers") | .id' <<< "$OUT")" ]]; then
  check "t4 no readyProbe → no readyProbe note" 0
else check "t4 no readyProbe → no readyProbe note" 1; fi
cfg "$R6/design-probe.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "design": {"provider": "figma", "liveRender": {"command": "yarn render:verify --route {route} --out {out}", "readyProbe": "http://localhost:3000/system/status"}} }
EOF
run_grill "$R6" "$R6/design-probe.json"
expect_noteval "t4 readyProbe with no servers → the operator starts that service" T4.readyprobe-without-servers "the operator starts it before each run"
expect_no_finding "t4 readyProbe with no servers is a note, not a finding" T4.readyprobe-without-servers
cfg "$R6/design-probe-servers.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}},
  "design": {"provider": "figma", "liveRender": {"command": "yarn render:verify --route {route} --out {out}", "readyProbe": "http://localhost:3000/system/status",
    "servers": [{"name": "api", "start": "node dist/main --port {port}", "port": 3000, "readyUrl": "http://localhost:{port}/"}]}} }
EOF
run_grill "$R6" "$R6/design-probe-servers.json"
if [[ -z "$(jq -r '.notEvaluated[] | select(.id == "T4.readyprobe-without-servers") | .id' <<< "$OUT")" ]]; then
  check "t4 readyProbe beside servers → no note" 0
else check "t4 readyProbe beside servers → no note" 1; fi

# A backend root whose config carries `design.provider` while the render harness lives in the
# frontend checkout. Byte-identical config to the R6 case above that DOES fire, so the tracked
# file set is the only difference between them.
R6B="$(mkrepo t4-be src/main.ts src/orders/orders.service.ts package.json)"
cfg "$R6B/design-bare.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}}, "design": {"provider": "figma"} }
EOF
run_grill "$R6B" "$R6B/design-bare.json"
expect_no_finding "t4 design.provider on a root that renders nothing → no FAIL" T4.design-liverender
expect_noteval "t4 design.provider on a root that renders nothing → not evaluated" \
  T4.design-liverender "rendering-surface probe"

# Suppression requires CONFIDENCE: outside a readable work tree the probe cannot speak, and a
# silent retirement of the design axis on a repo that DOES own the harness is the worse error.
# Over-firing is the cheaper one, so the finding stands.
R6N="$TMP/t4-nongit"; mkdir -p "$R6N/src"; : > "$R6N/src/main.ts"
cfg "$R6N/design-bare.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}}, "design": {"provider": "figma"} }
EOF
run_grill "$R6N" "$R6N/design-bare.json"
expect_finding "t4 design.provider outside a work tree → finding stands" T4.design-liverender "figma"

# --- reviewers.default: removed, so config-lint names it and the grill does not ------------
RD="$(mkrepo removed-default src/main.ts)"
cfg "$RD/set.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}}, "reviewers": {"default": ["security-reviewer", "a11y-reviewer"]} }
EOF
run_grill "$RD" "$RD/set.json"
if [[ "$RC" -eq 0 ]] && [[ "$(jq '[.findings[] | select(.key == "reviewers.default")] | length' <<< "$OUT")" -eq 0 ]]; then
  check "reviewers.default set → no grill finding on the key" 0
else
  check "reviewers.default set → no grill finding on the key (rc=$RC, got: $(_ids))" 1
fi

# --- AC-5: trigger 5 -----------------------------------------------------------------------
# Case C: `yarn test {file}` LOOKS fine; scripts.test = "vitest" underneath is what hangs. The
# watcher test therefore runs on the manifest script BODY, never the configured string.
R7="$(mkrepo t5-watch apps/web/App.tsx apps/web/src/app/P.tsx a.ts)"
cat > "$R7/package.json" <<'EOF'
{ "name": "t5", "scripts": {
    "test": "vitest",
    "test:run": "vitest run",
    "watchy": "jest --watch",
    "dev": "next dev",
    "serve": "webpack serve",
    "mon": "nodemon server.js",
    "vitepreview": "vite build",
    "lint": "eslint .",
    "wrapped": "npx vitest",
    "fmt": "prettier -w .",
    "vrun": "vitest --run",
    "tscw": "tsc -w" } }
EOF
cfg "$R7/c.json" <<EOF
{ $STD_HEAD,
  "commands": {"app":{
    "test": "yarn test:run",
    "lint": "npm run lint",
    "typecheck": null,
    "format": "yarn vitepreview",
    "lanes": [{"name":"setup","commands":["yarn watchy","yarn mon","yarn fmt","yarn vrun","yarn tscw","yarn test"]}],
    "extraLanes": [{"name":"extra","commands":["pnpm dev","bun serve","npm run wrapped"],"failureClass":"TYPE_ERROR"}]}} }
EOF
run_grill "$R7" "$R7/c.json"
# Case C's oracle rode the testFile slot until #574 retired the key: `yarn test` LOOKS
# fine and scripts.test = "vitest" underneath is what hangs, so the probe now rides a
# lanes command — same manifest-body resolution, different slot.
expect_finding "t5 watcher: bare vitest behind a fine-looking yarn alias (lanes slot)" \
  T5.watcher.app.lanes.0.5 'scripts.test = "vitest"' "never exits"
expect_no_finding "t5 non-watcher: vitest run" T5.watcher.app.test
expect_no_finding "t5 non-watcher: eslint ." T5.watcher.app.lint
expect_no_finding "t5 non-watcher: vite build" T5.watcher.app.format
expect_finding "t5 watcher: jest --watch (lanes slot)"        T5.watcher.app.lanes.0.0 "jest --watch"
expect_finding "t5 watcher: nodemon (lanes slot)"             T5.watcher.app.lanes.0.1 "nodemon"
expect_finding "t5 watcher: next dev (extraLanes slot)"       T5.watcher.app.extraLanes.0.0 "next dev"
expect_finding "t5 watcher: webpack serve (extraLanes slot)"  T5.watcher.app.extraLanes.0.1 "webpack serve"
expect_finding "t5 watcher: npx-wrapped vitest"               T5.watcher.app.extraLanes.0.2 "npx vitest"

# The two shapes the AC-5 narrowings exclude. Each is a script a mainstream repo really ships,
# and each was a finding on a valid config before the qualification: prettier's `-w` is
# `--write`, and vitest's `--run` is the flag spelling of the exiting `run` subcommand. A false
# finding is worse than a missed warning here: the consumer can do nothing about it.
expect_no_finding "t5 non-watcher: prettier -w (-w is --write, not watch)" T5.watcher.app.lanes.0.2
expect_no_finding "t5 non-watcher: vitest --run (flag spelling of the run subcommand)" T5.watcher.app.lanes.0.3
# ...and the rule the first of those narrows must still FIRE where -w really is watch, or the
# narrowing would have deleted the rule rather than qualified it.
expect_finding "t5 watcher: -w on a runner that defines it as watch (tsc)" \
  T5.watcher.app.lanes.0.4 "tsc -w"

# The `-w` allowlist, one case PER MEMBER rather than one for the bullet. An allowlist reviewed
# as prose reads as a single rule, so a member that fails the very predicate it instantiates
# ships unexecuted — which is exactly how `jest` got in: its `-w` is `--maxWorkers`, and
# `watch`/`watchAll` carry no alias, so `jest -w 4` was a finding on an ordinary script.
# Every membership below was decided against that runner's own CLI, not the flag's spelling.
R7b="$(mkrepo t5-wmatrix apps/web/App.tsx a.ts)"
cat > "$R7b/package.json" <<'EOF'
{ "name": "t5c", "scripts": {
    "w0":  "vitest bench -w",
    "w1":  "vite build -w",
    "w2":  "tsc -w",
    "w3":  "webpack -w",
    "w4":  "rollup -c -w",
    "w5":  "ava -w",
    "w6":  "mocha -w",
    "w7":  "sass -w src:dist",
    "w8":  "jest -w 4",
    "w9":  "tsup -w",
    "w10": "esbuild app.ts --bundle -w",
    "w11": "parcel build -w",
    "w12": "karma start -w",
    "w13": "nodemon -w src server.js" } }
EOF
cfg "$R7b/c.json" <<EOF
{ $STD_HEAD,
  "commands": {"app":{
    "lanes": [{"name":"wmatrix","commands":[
      "yarn w0","yarn w1","yarn w2","yarn w3","yarn w4","yarn w5","yarn w6","yarn w7",
      "yarn w8","yarn w9","yarn w10","yarn w11","yarn w12","yarn w13"]}]}} }
EOF
run_grill "$R7b" "$R7b/c.json"
# Members: each defines -w as watch, so each must FIRE. vitest/vite reach this arm only past an
# exiting subcommand — without one the earlier vitest/vite arm answers first.
expect_finding "t5 -w member vitest (vitest bench -w)" T5.watcher.app.lanes.0.0  "vitest bench -w"
expect_finding "t5 -w member vite (vite build -w)"     T5.watcher.app.lanes.0.1  "vite build -w"
expect_finding "t5 -w member tsc"                      T5.watcher.app.lanes.0.2  "tsc -w"
expect_finding "t5 -w member webpack"                  T5.watcher.app.lanes.0.3  "webpack -w"
expect_finding "t5 -w member rollup"                   T5.watcher.app.lanes.0.4  "rollup -c -w"
expect_finding "t5 -w member ava"                      T5.watcher.app.lanes.0.5  "ava -w"
expect_finding "t5 -w member mocha"                    T5.watcher.app.lanes.0.6  "mocha -w"
expect_finding "t5 -w member sass"                     T5.watcher.app.lanes.0.7  "sass -w src:dist"
# Non-members: each fails the predicate, so firing on any of them is a finding on a valid config.
# `jest` is the one that was harmful — the other four read no `-w` at all, so they were inert.
expect_no_finding "t5 -w non-member jest (-w is --maxWorkers, not watch)" T5.watcher.app.lanes.0.8
expect_no_finding "t5 -w non-member tsup (--watch only, no -w)"           T5.watcher.app.lanes.0.9
expect_no_finding "t5 -w non-member esbuild (--watch only, no -w)"        T5.watcher.app.lanes.0.10
expect_no_finding "t5 -w non-member parcel (watch is a subcommand)"       T5.watcher.app.lanes.0.11
expect_no_finding "t5 -w non-member karma (--auto-watch only)"            T5.watcher.app.lanes.0.12
# ...and `nodemon` still fires with a bare `-w`, via the token rule that owns it — which is why
# dropping it from the allowlist as unreachable changed no answer.
expect_finding "t5 nodemon -w still fires through the token rule" \
  T5.watcher.app.lanes.0.13 "nodemon -w src server.js"

# The missing-script half fires ONLY on the unambiguous `<pm> run <name>` form. `<pm> <name>`
# without the run verb may be a built-in subcommand (yarn workspaces, pnpm dlx), and a false
# finding on a valid config is a worse outcome than a missed warning.
R8="$(mkrepo t5-resolve apps/web/App.tsx apps/web/src/app/P.tsx a.ts)"
cat > "$R8/package.json" <<'EOF'
{ "name": "t5b", "scripts": { "test": "vitest run" } }
EOF
cfg "$R8/c.json" <<EOF
{ $STD_HEAD,
  "commands": {"app":{
    "lint": "npm run lint",
    "test": "yarn workspaces foreach -A run test",
    "typecheck": "npx tsc --noEmit",
    "format": "yarn prettier --write ."}} }
EOF
run_grill "$R8" "$R8/c.json"
expect_finding "t5 missing script: explicit \`npm run lint\` with no scripts.lint" \
  T5.missing-script.app.lint "no scripts.lint"
expect_noteval "t5 ambiguous \`yarn workspaces …\` → not evaluated" T5.app.test "ambiguous"
expect_no_finding "t5 ambiguous form is never flagged" T5.missing-script.app.test
expect_noteval "t5 non-pm \`npx tsc\` → not evaluated" T5.app.typecheck "not an unambiguous"
expect_noteval "t5 \`yarn prettier\` (no run verb, not a script) → not evaluated" T5.app.format "ambiguous"

# No manifest at all (python/go/rust/bun consumers): trigger 5 must state non-evaluation
# rather than pass silently — and the notice must NOT ride in findings[]: it has no proposal.
R9="$(mkrepo t5-nomanifest apps/web/App.tsx apps/web/src/app/P.tsx a.ts)"
cfg "$R9/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "pytest", "lint": "ruff check ."}} }
EOF
run_grill "$R9" "$R9/c.json"
expect_noteval "t5 no root package.json → non-evaluation" T5.app "no readable root package.json"
if [[ "$(jq -r '[.findings[] | select(.id | startswith("T5."))] | length' <<< "$OUT")" == "0" ]]; then
  check "t5 non-evaluation emits no finding" 0
else
  check "t5 non-evaluation leaked into findings[]" 1
fi

# --- trigger 5 in a subdirectory: npm --prefix, yarn --cwd and pnpm -C ----------------------
SUB="$(mkrepo t5-sub README.md)"
sub_scripts() { # $1 directory under $SUB, . for the root, $2 the scripts object
  mkdir -p "$SUB/$1"; printf '{ "scripts": %s }\n' "$2" > "$SUB/$1/package.json"
}
sub_run() { # $1 commands.app.test, $2 (optional) the whole commands.app object instead
  jq -n --arg t "$1" --argjson app "${2:-null}" \
    '{configVersion: 3, tracker: {type: "github"}, commands: {app: ($app // {test: $t})}}' > "$SUB/c.json"
  run_grill "$SUB" "$SUB/c.json"
}
t5_ids() { jq -r --arg a "$1" '[.[$a][].id | select(startswith("T5."))] | sort | join(" ")' <<< "$OUT"; }
expect_t5() { # $1 label, $2 exactly the T5 finding ids, sorted, $3 exactly the T5 note ids, sorted
  local f n; f="$(t5_ids findings)"; n="$(t5_ids notEvaluated)"
  if [[ "$RC" -eq 0 && "$f" == "$2" && "$n" == "$3" ]]; then check "$1" 0
  else check "$1 (rc=$RC, findings: '$f', notes: '$n')" 1; fi
}
SUB_W=T5.watcher.app.test.frontend.test
SUB_M=T5.missing-script.app.test.frontend
PRESENT_NOTE="no configured command was checked for a missing script or a watcher"
SUB_ONLY_NOTE="only the scripts that a command calls in a subdirectory were checked"

# With no root package.json, so T5.app is always there.
sub_scripts frontend '{"test": "vitest", "once": "vitest run", "lint": "eslint . --watch", "unit": "jest",
  "npx": "npx vitest", "off": "vitest --watch=false", "vwatch": "vitest watch", "vite": "vite",
  "jestwatch": "jest --watch", "jestall": "jest --watchAll", "tsc": "tsc -w"}'
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is a watcher" "$SUB_W" T5.app
  expect_finding "t5 sub: \`$c\` quotes the call and names the manifest" "$SUB_W" "\"$c\"" 'frontend/package.json scripts.test = "vitest"' "never exits"
done <<'EOF'
npm --prefix frontend run test
npm --prefix frontend test
yarn --cwd frontend run test
yarn --cwd frontend test
pnpm -C frontend run test
pnpm -C frontend test
npm --prefix ./frontend/ run test
corepack yarn@1.22.19 --cwd frontend test
corepack pnpm@9.0.0 -C frontend test
corepack yarn --cwd frontend run test
EOF
check "t5 sub: the key is the slot, and there is no value" \
  "$(jq -e --arg i "$SUB_W" '.findings[] | select(.id == $i) | .key == "commands.app.test" and (has("value") | not)' <<< "$OUT" >/dev/null; echo $?)"

# The command that detect.sh drafts, not a copy of it.
for lock in package-lock.json yarn.lock pnpm-lock.yaml; do
  : > "$SUB/frontend/$lock"
  c="$(DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1 bash "$HERE/detect.sh" "$SUB" 2>/dev/null | jq -r '.commands.test.value // "none"')"
  sub_run "$c"
  expect_t5 "t5 sub: what detect.sh drafts beside $lock (\`$c\`) is a watcher" "$SUB_W" T5.app
  rm "$SUB/frontend/$lock"
done

# One part of a joined command, in either place.
for c in "./mvnw -B -ntp test && npm --prefix frontend run test" "npm --prefix frontend run test && ./mvnw -B -ntp test" \
         "./mvnw test&&npm --prefix frontend run test" "./mvnw test -Dx='a && b; c' && npm --prefix frontend run test"; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is read" "$SUB_W" T5.app
  expect_finding "t5 sub: \`$c\` quotes the call only" "$SUB_W" '"npm --prefix frontend run test"'
done

# A script that runs once, by its body or by the arguments that reach it.
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` runs once" "" T5.app
done <<'EOF'
npm --prefix frontend run once
npm --prefix frontend run test -- --run
npm --prefix frontend run test run
yarn --cwd frontend test --run
yarn --cwd frontend run test -- --run
pnpm -C frontend run test run
npm --prefix frontend run unit --watch
npm --prefix frontend run unit -- -t "next dev"
npm --prefix frontend run test -- --watch=false
npm --prefix frontend run test -- --no-watch
yarn --cwd frontend test --watch=false
yarn --cwd frontend test --watch false
pnpm -C frontend run test --no-watch
pnpm -C frontend run test --run
pnpm -C frontend test -- --run
npm --prefix frontend run npx -- --watch=false
npm --prefix frontend run off
npm --prefix frontend run jestwatch -- --watch=false
npm --prefix frontend run jestall -- --watchAll=false
yarn --cwd frontend run tsc --watch false
EOF
# A call that still watches: an option after a `--` that reaches the runner is not read, and turning
# off one option does not turn off another one or a server.
while IFS='|' read -r s c; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` still watches" "T5.watcher.app.test.frontend.$s" T5.app
done <<'EOF'
test|pnpm -C frontend run test -- --run
test|pnpm -C frontend run test -- --watch=false
test|pnpm -C frontend run test -- run
test|npm --prefix frontend run test -- -- --run
npx|pnpm -C frontend npx -- --run
jestwatch|pnpm -C frontend run jestwatch -- --watch=false
jestwatch|npm --prefix frontend run jestwatch -- --watchAll=false
jestall|npm --prefix frontend run jestall -- --watch=false
off|npm --prefix frontend run off -- --watch
vwatch|npm --prefix frontend run vwatch -- --watch=false
vite|npm --prefix frontend run vite -- --watch=false
EOF
sub_run "npm --prefix frontend run test --run"
expect_t5 "t5 sub: npm keeps a flag before -- for itself, so vitest still watches" "$SUB_W" T5.app
sub_run "yarn --cwd frontend run unit --watch"
expect_t5 "t5 sub: an argument can make a script a watcher" T5.watcher.app.test.frontend.unit T5.app

# A directory with a space.
sub_scripts "my app" '{"test": "vitest"}'
for c in 'npm --prefix "my app" run test' "npm --prefix 'my app' run test" 'npm --prefix my\ app run test'; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is a watcher" "T5.watcher.app.test.my app.test" T5.app
  expect_finding "t5 sub: \`$c\` is quoted as the config holds it" "T5.watcher.app.test.my app.test" "\"$c\"" "my app/package.json"
done

# Not a directory below the root, or a word the shell would expand: no subdirectory call.
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is not read" "" T5.app
  expect_noteval "t5 sub: \`$c\` keeps the present note" T5.app "$PRESENT_NOTE"
done <<'EOF'
npm --prefix . run test
npm --prefix ../frontend run test
npm --prefix frontend/../frontend run test
npm --prefix /frontend run test
npm --prefix ~/frontend run test
npm --prefix $DIR run test
npm --prefix front* run test
npm --prefix frontend run $NAME
npm --prefix 'frontend run test
EOF
sub_run "npm --prefix frontend run once # && npm --prefix frontend run test"
expect_t5 "t5 sub: a call in a comment is not read" "" T5.app

# A script or a manifest that is not there.
for c in "npm --prefix frontend run nope" "pnpm -C frontend run nope"; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is a missing script" "$SUB_M.nope" T5.app
  expect_finding "t5 sub: \`$c\` names the manifest" "$SUB_M.nope" "\"$c\"" "frontend/package.json has no scripts.nope"
done
while IFS='|' read -r c reason; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` is a note" "" "T5.app T5.app.test.frontend.nope"
  expect_noteval "t5 sub: \`$c\` says why" T5.app.test.frontend.nope "$reason"
done <<'EOF'
yarn --cwd frontend run nope|installed binary
yarn --cwd frontend nope|ambiguous
npm --prefix frontend nope|ambiguous
pnpm -C frontend nope|ambiguous
EOF
mkdir -p "$SUB/broken"; printf '{ "scripts": ' > "$SUB/broken/package.json"
for d in absent broken; do
  sub_run "npm --prefix $d run test"
  expect_t5 "t5 sub: $d/package.json is a note" "" "T5.app T5.app.test.$d.test"
  expect_noteval "t5 sub: the note names $d/package.json" "T5.app.test.$d.test" "$d/package.json"
  expect_noteval "t5 sub: with $d/package.json only, the root note keeps its text" T5.app "$PRESENT_NOTE"
done

# The note for a repo with no root package.json.
sub_run "./mvnw test && npm --prefix frontend run test"
expect_noteval "t5 sub: the root note says what was checked" T5.app "$SUB_ONLY_NOTE"
sub_run "npm --prefix frontend run once"
expect_noteval "t5 sub: also when the script is fine" T5.app "$SUB_ONLY_NOTE"
sub_run "pytest"
expect_noteval "t5 sub: \`pytest\` keeps the present note" T5.app "$PRESENT_NOTE"

# Two calls in one command.
sub_scripts admin '{"test": "vitest"}'; sub_scripts web '{"test": "jest --watch"}'
sub_run "npm --prefix admin run test && yarn --cwd web test"
expect_t5 "t5 sub: two directories give two findings" "T5.watcher.app.test.admin.test T5.watcher.app.test.web.test" T5.app
sub_run "npm --prefix frontend run test && npm --prefix frontend run lint"
expect_t5 "t5 sub: two scripts of one directory give two findings" "T5.watcher.app.test.frontend.lint $SUB_W" T5.app
for c in "yarn --cwd frontend test --run && yarn --cwd frontend test" "yarn --cwd frontend test && yarn --cwd frontend test --run"; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` gives one result, the watcher" "$SUB_W" T5.app
  expect_finding "t5 sub: \`$c\` quotes the call that watches" "$SUB_W" '"yarn --cwd frontend test",'
done

# A command whose directory or exit is not known keeps the present result, beside the same call alone.
sub_scripts . '{"test": "vitest", "once": "vitest run", "off": "vitest --watch=false"}'
sub_run "npm run off"
expect_t5 "t5 sub: a root script with --watch=false keeps the present finding" T5.watcher.app.test ""
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 sub: \`$c\` keeps the present result" "" T5.app.test
  expect_noteval "t5 sub: \`$c\` keeps the present text" T5.app.test "\"$c\" "
done <<'EOF'
cd app && npm --prefix frontend run test
pushd app && npm --prefix frontend run test
yarn test; npm --prefix frontend run test
npm --prefix frontend run test; true
npm --prefix frontend run test | tee log
npm --prefix frontend run test || true
npm --prefix frontend run test & wait
npm --prefix frontend run test > log
npm --prefix frontend run test < input
(npm --prefix frontend run test)
npm --prefix frontend run test -- $(cat args)
npm --prefix frontend run test -- `cat args`
CI=1 npm --prefix frontend run test
npm --prefix=frontend run test
yarn --cwd frontend --silent test
EOF
sub_run $'npm --prefix frontend run test\ntrue'
expect_t5 "t5 sub: a line break keeps the present result" "" T5.app.test
sub_run "" '{"lanes": [{"name": "a", "cwd": "app", "commands": ["npm --prefix frontend run test"]},
  {"name": "b", "cwd": ".", "commands": ["npm --prefix frontend run test"]}, {"name": "c", "commands": ["npm --prefix frontend run test"]}],
  "extraLanes": [{"name": "d", "commands": ["npm --prefix frontend run test"]}]}'
expect_t5 "t5 sub: only the lane with its own cwd keeps the present result" \
  "T5.watcher.app.extraLanes.0.0.frontend.test T5.watcher.app.lanes.1.0.frontend.test T5.watcher.app.lanes.2.0.frontend.test" T5.app.lanes.0.0
expect_noteval "t5 sub: the note of that lane names its directory" T5.app.lanes.0.0 "runs in app, the cwd of its lane"

# Beside a root script: the root finding is the present one to the letter.
ROOT_W='commands.app.test is "yarn test && npm --prefix frontend run test", which resolves to package.json scripts.test = "vitest" — a watch-mode command that never exits.'
sub_run "yarn test && npm --prefix frontend run test"
expect_t5 "t5 sub: the root finding stays, and the subdirectory adds one" "T5.watcher.app.test $SUB_W" ""
check "t5 sub: the root finding keeps its key and its text" \
  "$(jq -e --arg e "$ROOT_W" '.findings[] | select(.id == "T5.watcher.app.test") | .evidence == $e and .key == "commands.app.test"
     and (.proposal | startswith("Point commands.app.test at a script that runs once and exits"))' <<< "$OUT" >/dev/null; echo $?)"
sub_run "npm run nope && npm --prefix frontend run once"
expect_t5 "t5 sub: a missing root script stays a finding" T5.missing-script.app.test ""

# The parts that no check read are quoted in one note.
expect_unread() { # $1 command, $2 the T5 finding ids, $3 the parts the note quotes, as it joins them
  sub_run "$1"
  expect_t5 "t5 sub: \`$1\` gives one note" "$2" T5.app.test
  expect_noteval "t5 sub: \`$1\` quotes each unread part" T5.app.test "was not checked: $3 —"
}
expect_unread "./mvnw -B -ntp test && npm --prefix frontend run test" "$SUB_W" '"./mvnw -B -ntp test"'
expect_unread "npm --prefix frontend run test && ./mvnw test && yarn test" "$SUB_W T5.watcher.app.test.test" '"./mvnw test"'
expect_unread "make a && npm --prefix frontend run once && yarn --cwd web --silent test" "" '"make a", "yarn --cwd web --silent test"'
expect_unread "yarn nope && npm --prefix frontend run test" "$SUB_W" '"yarn nope"'
sub_run "yarn once && npm --prefix frontend run once"
expect_t5 "t5 sub: with every part read there is no note" "" ""

# --- trigger 5 at the root: what a call can run beside a script of the root package.json ------
sub_scripts . '{"test": "vitest", "once": "vitest run", "lint": "eslint ."}'
while IFS='|' read -r reason c; do
  sub_run "$c"
  expect_t5 "t5 root: \`$c\` gives a note and no finding" "" T5.app.test
  expect_noteval "t5 root: \`$c\` says why" T5.app.test "\"$c\" $reason"
done <<'EOF'
names no script of package.json — `yarn run` also runs an installed binary|yarn run eslint .
names no script of package.json — `yarn run` also runs an installed binary|yarn run eslint . --max-warnings 0
names no script of package.json — `bun run` also runs an installed binary|bun run eslint .
holds the option "--silent" before any `--`|yarn run --silent eslint
holds the option "-s" before any `--`|npm run -s test
holds the option "--workspace" before any `--`|npm run build --workspace web
holds the option "--if-present" before any `--`|pnpm run --if-present nope
holds the option "-s" before any `--`|npm run -s test | tee log
names its script with a character that the shell or npm can expand|npm run $NAME
names its script with a character that the shell or pnpm can expand|pnpm run /^build:/
names no script of package.json — `yarn run` also runs an installed binary|yarn run eslint . | tee log
EOF
sub_scripts . '{"test": "vitest", "once": "vitest run"}'
sub_run "npm run lint --workspace web"
expect_t5 "t5 root: a script of a workspace is a note" "" T5.app.test
sub_scripts . '{"test": "vitest", "once": "vitest run", "lint": "eslint ."}'
for c in "npm run eslint" "pnpm run eslint" "npm run eslint -- --fix" "npm run eslint | tee log"; do
  sub_run "$c"
  expect_t5 "t5 root: \`$c\` is a missing script" T5.missing-script.app.test ""
  expect_finding "t5 root: \`$c\` keeps the present text" T5.missing-script.app.test "commands.app.test is \"$c\", but package.json has no scripts.eslint."
done
# Only an option of the call itself counts in a command that is not split.
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 root: \`$c\` has no option of its own" T5.missing-script.app.test ""
done <<'EOF'
npm run eslint | tee -a log
npm run eslint|tee -a log
npm run eslint; ls -la
pnpm run eslint || ls -la
npm run eslint && ls -la | tee log
npm run eslint 2>&1 | tee -a log
npm run eslint & ls -la
npm run eslint $(ls -la)
npm run eslint `ls -la`
npm run eslint "a -b" | tee log
npm run eslint > log # -s
EOF
sub_run $'npm run eslint\nls -la'
expect_t5 "t5 root: an option on the next line is not one of the call" T5.missing-script.app.test ""
while IFS= read -r c; do
  sub_run "$c"
  expect_t5 "t5 root: \`$c\` has an option of its own" "" T5.app.test
  expect_noteval "t5 root: \`$c\` names that option" T5.app.test 'holds the option "-s" before any'
done <<'EOF'
npm run eslint -s|tee -a log
npm run eslint -s; ls -la
npm run eslint > log -s
npm run eslint 2>&1 -s | tee -a log
npm run eslint &> log -s
npm run eslint >| log -s
npm run eslint "a;b" -s | tee log
npm run eslint a\;b -s | tee log
npm run eslint $(ls -la; date) -s
npm run eslint "-s" | tee log
EOF
sub_run "npm run test --workspace web"
expect_t5 "t5 root: a script that is there keeps its finding beside an option" T5.watcher.app.test ""

# A lane that runs in another directory.
sub_scripts web '{"check": "tsc", "test": "vitest run"}'
sub_run "" '{"lanes": [{"name": "a", "cwd": "web", "commands": ["npm run check", "npm run test", "npm run test && npm run check"]},
  {"name": "b", "cwd": "./", "commands": ["npm run test"]}]}'
expect_t5 "t5 root: a lane with another cwd gives notes only, and ./ is the root" T5.watcher.app.lanes.1.0 \
  "T5.app.lanes.0.0 T5.app.lanes.0.1 T5.app.lanes.0.2"
expect_noteval "t5 root: the note says where the command runs and what is read" T5.app.lanes.0.0 \
  '"npm run check" runs in web, the cwd of its lane — only the root package.json is read'

# Every part of a chain.
expect_unread "./mvnw test && npm run test" T5.watcher.app.test.test '"./mvnw test"'
expect_finding "t5 chain: a later finding quotes its part and names the root manifest" T5.watcher.app.test.test \
  'commands.app.test runs "npm run test", which resolves to the root package.json scripts.test = "vitest"' "never exits"
sub_run "npm run lint && npm run test"
expect_t5 "t5 chain: a watcher in the last part" T5.watcher.app.test.test ""
sub_run "npm run lint&&npm run test"
expect_t5 "t5 chain: the same with no spaces" T5.watcher.app.test.test ""
sub_run "npm run lint && npm run nope"
expect_t5 "t5 chain: a missing script in the last part" T5.missing-script.app.test.nope ""
expect_finding "t5 chain: the missing script is named" T5.missing-script.app.test.nope \
  'commands.app.test runs "npm run nope", but the root package.json has no scripts.nope.'
sub_run "npm run test && npm run nope && pnpm run gone"
expect_t5 "t5 chain: the first part keeps the present id" \
  "T5.missing-script.app.test.gone T5.missing-script.app.test.nope T5.watcher.app.test" ""
expect_finding "t5 chain: the first part keeps the present text" T5.watcher.app.test \
  'commands.app.test is "npm run test && npm run nope && pnpm run gone", which resolves to package.json scripts.test = "vitest"'
for c in "npm run test && yarn test" "npm run nope && npm run once && pnpm run nope"; do
  sub_run "$c"
  check "t5 chain: \`$c\` gives one finding for one script (got: $(t5_ids findings))" \
    "$(jq -e '[.findings[].id | select(startswith("T5."))] | length == 1' <<< "$OUT" >/dev/null; echo $?)"
done
sub_run "npm run once && yarn run eslint . && npm run -s lint && make a"
expect_t5 "t5 chain: the calls that are only noted share one note" "" T5.app.test
expect_noteval "t5 chain: that note quotes them" T5.app.test 'was not checked: "yarn run eslint .", "npm run -s lint", "make a" —'
expect_noteval "t5 chain: that note says why for yarn run" T5.app.test "\"yarn run eslint .\" names no script of package.json — \`yarn run\` also runs an installed binary"
expect_noteval "t5 chain: that note says why for an option" T5.app.test '"npm run -s lint" holds the option "-s"'
# shellcheck disable=SC2016  # the command holds the literal $NAME
expect_unread 'npm run lint && npm run $NAME' "" '"npm run $NAME"'
sub_run "npm run test; npm run nope"
expect_t5 "t5 chain: a command that is not split keeps the present result" T5.missing-script.app.test ""
rm "$SUB/package.json"
sub_run "./mvnw test && npm run test"
expect_t5 "t5 chain: with no root package.json there is only the present note" "" T5.app
expect_noteval "t5 chain: that note keeps its text" T5.app "$PRESENT_NOTE"
sub_run "" '{"lanes": [{"name": "a", "cwd": "web", "commands": ["npm run check"]}]}'
expect_t5 "t5 root: nor for a lane with another cwd" "" T5.app

# --- trigger 8: a command that holds another version than the directory pins -----------------
SUB="$(mkrepo t8 README.md)"
COREPACK_STUB="$TMP/corepack-stub"; mkdir -p "$COREPACK_STUB"
printf '#!/bin/sh\nexit 9\n' > "$COREPACK_STUB/corepack"; chmod +x "$COREPACK_STUB/corepack"
T8_WEB=T8.stale-pin.app.web
pin_dir() { # $1 directory, $2 packageManager, none when empty, $3 (optional) scripts → writes its package.json
  mkdir -p "$SUB/$1"
  jq -n --arg p "$2" --argjson s "${3:-"{}"}" '{scripts: $s} + (if $p == "" then {} else {packageManager: $p} end)' > "$SUB/$1/package.json"
}
expect_t8() { # $1 label, $2 exactly the T8 finding ids, sorted, $3 exactly the T8 note ids, sorted
  local got; got="$(jq -r '[.findings, .notEvaluated | [.[].id | select(startswith("T8."))] | sort | join(" ")] | join("|")' <<< "$OUT")"
  if [[ "$RC" -eq 0 && "$got" == "$2|$3" ]]; then check "$1" 0; else check "$1 (rc=$RC, got: $got)" 1; fi
}
expect_text() { # $1 label, $2 id, $3 evidence, $4 the start of the proposal
  if jq -e --arg i "$2" --arg e "$3" --arg p "$4" '.findings[] | select(.id == $i) | .evidence == $e and (.proposal | startswith($p))' <<< "$OUT" >/dev/null; then check "$1" 0
  else check "$1 (got: $(_hit "$2"))" 1; fi
}

pin_dir web "yarn@4.11.0+sha224.fff"; pin_dir ui "pnpm@9.12.3"
sub_run "" '{"lint": "corepack yarn@4.10.3 --cwd web lint",
  "test": "corepack pnpm@9.12.3 -C ui test && corepack yarn@4.10.3+sha512.abc --cwd ./web/ test && corepack yarn@4.10.3 --cwd web e2e",
  "typecheck": "corepack yarn@4.9.0 --cwd web tsc", "format": "corepack yarn@4.11.0 --cwd web format",
  "lanes": [{"name": "own", "cwd": "app", "commands": ["corepack yarn@4.8.0 --cwd web own"]},
    {"name": "setup", "commands": ["true", "corepack yarn@4.10.3 --cwd web gen"]}],
  "extraLanes": [{"name": "build", "commands": ["corepack yarn@4.10.3 --cwd web build"]}],
  "testRunners": [{"when": ["x"], "command": "bash {file}"},
    {"when": ["web/*.test.ts"], "command": "corepack yarn@4.10.3 --cwd web test --reporter=json --outputFile={report} --bail=0 {files}"}]}'
expect_t8 "t8: stale calls in every kind of slot give one finding" "$T8_WEB" ""
expect_text "t8: the evidence names the pin and each slot, and the proposal the text to write" "$T8_WEB" \
  "web/package.json pins yarn@4.11.0, but commands.app runs another version there: yarn@4.10.3 in test, lint, lanes.1.1, extraLanes.0.0, testRunners.1; yarn@4.9.0 in typecheck." \
  "Start each yarn call for web with \`corepack yarn@4.11.0+sha224.fff\` in: test, lint, lanes.1.1, extraLanes.0.0, testRunners.1, typecheck. "
check "t8: the key is the entry, and there is no value" \
  "$(jq -e --arg i "$T8_WEB" '.findings[] | select(.id == $i) | .key == "commands.app" and (has("value") | not)' <<< "$OUT" >/dev/null; echo $?)"

pin_dir ui "pnpm@9.13.0"
sub_run "corepack pnpm@9.12.3 -C ui test && corepack yarn@4.10.3 --cwd web test"
expect_t8 "t8: two stale directories give two findings" "T8.stale-pin.app.ui $T8_WEB" ""

# The pin names another manager now.
pin_dir web "pnpm@9.12.3+sha512.abc"
sub_run "corepack yarn@4.10.3 --cwd web test"
expect_text "t8: another manager: write the command for it" "$T8_WEB" \
  "web/package.json pins pnpm@9.12.3, but commands.app runs another version there: yarn@4.10.3 in test." \
  "web/package.json pins another manager, pnpm@9.12.3: write the call for web as a pnpm command, with its options, in: test. "
if grep -qF 'corepack pnpm@' <<< "$(_hit "$T8_WEB")"; then check "t8: another manager: no exact text" 1; else check "t8: another manager: no exact text" 0; fi
sub_run "" '{"test": "corepack yarn@4.10.3 --cwd web test", "lint": "corepack pnpm@9.0.0 -C web lint"}'
expect_text "t8: both kinds: the slots are named apart" "$T8_WEB" \
  "web/package.json pins pnpm@9.12.3, but commands.app runs another version there: yarn@4.10.3 in test; pnpm@9.0.0 in lint." \
  "Start each pnpm call for web with \`corepack pnpm@9.12.3+sha512.abc\` in: lint. web/package.json pins another manager, pnpm@9.12.3: write the call for web as a pnpm command, with its options, in: test. "

# The same version, or nothing that names one.
while IFS='|' read -r p c; do
  pin_dir web "$p"; sub_run "$c"
  expect_t8 "t8: \`$c\` beside the pin $p: nothing" "" ""
done <<'EOF'
yarn@4.10.3|corepack yarn@4.10.3 --cwd web test
yarn@4.10.3|corepack yarn@4.10.3+sha512.abc --cwd web test
yarn@4.10.3+sha512.abc|corepack yarn@4.10.3 --cwd web test
yarn@4.10.3+sha512.abc|corepack yarn@4.10.3+sha224.def --cwd web test
yarn@4.11.0|corepack yarn --cwd web test
yarn@4.11.0|corepack yarn@4 --cwd web test
yarn@4.11.0|yarn --cwd web test
yarn@4.11.0|corepack yarn@4.10.3 --version
yarn@4.11.0|cd web && corepack yarn@4.10.3 test
EOF
sub_run "" '{"lanes": [{"name": "own", "cwd": "app", "commands": ["corepack yarn@4.10.3 --cwd web test"]}]}'
expect_t8 "t8: a lane with its own cwd: nothing" "" ""

# A pin that cannot be compared.
STALE_CALL="corepack yarn@4.10.3 --cwd web test && corepack yarn@4.9.0 --cwd web lint"
while IFS='|' read -r p reason; do
  case "$p" in
    absent) rm -f "$SUB/web/package.json" ;;
    broken) printf '{ "packageManager": ' > "$SUB/web/package.json" ;;
    none) pin_dir web "" ;;
    *) pin_dir web "$p" ;;
  esac
  sub_run "$STALE_CALL"
  expect_t8 "t8: pin $p: one note" "" "$T8_WEB"
  expect_noteval "t8: pin $p: the reason" "$T8_WEB" "$reason"
done <<'EOF'
absent|web/package.json is not there or not readable
broken|web/package.json is not there or not readable
none|web/package.json has no packageManager
yarn@^4|web/package.json pins yarn@^4, which is not an exact version
EOF

# What onboarding drafts for the present pin, and the T5 results beside it.
pin_dir web "yarn@4.10.3+sha512.abc" '{"test": "vitest", "lint": "eslint ."}'; : > "$SUB/web/yarn.lock"
jq '.devDependencies = {vitest: "^3.0.0"}' "$SUB/web/package.json" > "$TMP/pj.json"; cp "$TMP/pj.json" "$SUB/web/package.json"
: > "$SUB/web/a.test.ts"; git -C "$SUB" add web
PINNED_COMMANDS="$(PATH="$COREPACK_STUB:$PATH" DETECT_SKIP_COREPACK='' DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1 \
  bash "$HERE/detect.sh" "$SUB" 2>/dev/null | jq -c '.commands | {test: .test.value, lint: .lint.value}')"
PATH="$COREPACK_STUB:$PATH" DETECT_SKIP_COREPACK='' sub_run "" "$PINNED_COMMANDS"
PINNED_RUNNER="$(jq -c '.findings[] | select(.id == "T6.testRunners.app.js.web") | .value' <<< "$OUT")"
check "t8: the proposed test runner starts with the pin (got: $PINNED_RUNNER)" \
  "$(jq -e '.command | startswith("corepack yarn@4.10.3+sha512.abc --cwd web vitest run --reporter=json ")' <<< "$PINNED_RUNNER" >/dev/null; echo $?)"
PINNED_APP="$(jq -c --argjson r "$PINNED_RUNNER" '. + {testRunners: [$r]}' <<< "$PINNED_COMMANDS")"
sub_run "" "$PINNED_APP"
expect_t8 "t8: what onboarding drafts for the present pin: nothing" "" ""
pin_dir web "yarn@4.11.0" '{"test": "vitest", "lint": "eslint ."}'
sub_run "" "$PINNED_APP"
expect_finding "t8: the same draft is stale once the pin changes" "$T8_WEB" "yarn@4.10.3 in test, lint, testRunners.0."
expect_t5 "t8: the watcher in the same command is still found" T5.watcher.app.test.web.test T5.app

# --- AC-1: which commands entry is evaluated ------------------------------------------------
# /dev-pipeline:run reads the sole `commands` key, else the key named after the checkout's
# directory. The grill inspects exactly that entry; every other one is REPORTED, never reached.
RP="$(mkrepo scoping-be apps/web/App.tsx apps/web/src/app/P.tsx a.ts)"
cat > "$RP/package.json" <<'EOF'
{ "name": "scoping-be", "scripts": {} }
EOF
cfg "$RP/c.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"},
  "commands": {"scoping-be":{"lint":"npm run lint"},
               "scoping-fe":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/c.json"
expect_finding "scoping: the entry named after the checkout IS checked" T5.missing-script.scoping-be.lint "no scripts.lint"
expect_no_finding "scoping: another checkout's entry is NOT checked" T5.missing-script.scoping-fe.lint
expect_noteval "scoping: another checkout's entry is reported as not-evaluated" commands.scoping-fe "reads commands.scoping-be"

# A sole key is read whatever it is called — the directory name only breaks a tie.
cfg "$RP/sole.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"}, "commands": {"api":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/sole.json"
expect_finding "scoping: a sole commands key is checked whatever its name" T5.missing-script.api.lint "no scripts.lint"

# Two keys, neither named after the checkout: the lane reads no entry, so none is inspected and
# each is reported rather than one being picked.
cfg "$RP/none.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"},
  "commands": {"be":{"lint":"npm run lint"}, "fe":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/none.json"
expect_no_finding "scoping: no entry named after the checkout → be not checked" T5.missing-script.be.lint
expect_no_finding "scoping: no entry named after the checkout → fe not checked" T5.missing-script.fe.lint
expect_noteval "scoping: each entry is reported when none is named after the checkout" commands.be "none is named after this checkout's directory"

# A linked worktree resolves to its MAIN checkout's name, as the lane does: the worktree's own
# directory name is not a commands key anyone writes.
git -C "$RP" add package.json >/dev/null 2>&1
git -C "$RP" commit -qm base >/dev/null 2>&1
git -C "$RP" worktree add -q "$TMP/scoping-wt-elsewhere" >/dev/null 2>&1
cp "$RP/c.json" "$TMP/scoping-wt-elsewhere/c.json"
run_grill "$TMP/scoping-wt-elsewhere" "$TMP/scoping-wt-elsewhere/c.json"
expect_finding "scoping: a linked worktree reads its main checkout's entry" T5.missing-script.scoping-be.lint "no scripts.lint"

# --- #1063: trigger 6, testRunners on a vitest or jest repo ----------------------------------
# The proposed entry is only worth drafting if the lint the config must pass accepts it, so each
# `value` goes through dev-pipeline's config-lint.sh inside a real config, never a stub. The lockfile
# shapes are the three package managers' own: yarn berry and v1 entry headers, pnpm's packages
# keys, npm's `packages["node_modules/<name>"]` (v2/v3) and `dependencies` (v1).
# config-lint sits in the sibling plugin: plugins/dev-pipeline/ in the repo, and
# <cache>/dev-pipeline/<version>/ in an install, one directory deeper.
LINT="$HERE/../../../../dev-pipeline/tools/config-lint.sh"
if [[ ! -f "$LINT" ]]; then
  for LINT in "$HERE"/../../../../../dev-pipeline/*/tools/config-lint.sh; do :; done
fi
_val() { jq -c --arg i "$1" '.findings[] | select(.id==$i) | .value // empty' <<< "$OUT"; }
expect_value() { # $1 label, $2 id, $3 format, $4 command, $5.. globs the `when` must hold
  local label="$1" id="$2" fmt="$3" cmd="$4" v g; shift 4
  v="$(_val "$id")"
  if [[ -z "$v" ]]; then check "$label (finding '$id' carries no value; got: $(_ids))" 1; return; fi
  if [[ "$(jq -r '.format' <<< "$v")" != "$fmt" || "$(jq -r '.command' <<< "$v")" != "$cmd" ]]; then
    check "$label (value is $v)" 1; return
  fi
  for g in "$@"; do
    jq -e --arg g "$g" '.when | index([$g])' <<< "$v" >/dev/null || { check "$label (when lacks '$g': $v)" 1; return; }
  done
  # The proposal embeds the same JSON, so doctor's prose rendering shows the exact entry.
  if ! jq -e --arg v "$v" '.findings[] | select(.id=="'"$id"'") | .proposal | contains($v)' <<< "$OUT" >/dev/null; then
    check "$label (the proposal does not embed the value)" 1; return
  fi
  jq -n --argjson v "$v" '{configVersion: 3, tracker: {type: "github"}, commands: {app: {testRunners: [$v]}}}' > "$TMP/lint-value.json"
  if bash "$LINT" "$TMP/lint-value.json" >/dev/null 2>"$TMP/lint-value.err"; then check "$label" 0
  else check "$label (config-lint refuses the value: $(head -3 "$TMP/lint-value.err" | tr '\n' ' '))" 1; fi
}

# AC-1: vitest behind yarn berry, the configured form. scripts.test IS one run of vitest, so the
# entry extends `yarn test`. `@vitest/ui` sits in the lockfile with another version: a parse that
# reads it as vitest names the wrong version.
RV="$(mkrepo t6-vitest-berry src/a.test.ts src/b.spec.tsx src/c.ts README.md)"
cat > "$RV/package.json" <<'EOF'
{ "name": "v", "scripts": { "test": "vitest run", "test:e2e": "vitest run -c vitest.e2e.config.ts",
    "test:int": "vitest --config=vitest.int.ts run", "lint": "eslint ." },
  "devDependencies": { "vitest": "^3.2.4", "@vitest/ui": "^9.9.9" } }
EOF
cat > "$RV/yarn.lock" <<'EOF'
__metadata:
  version: 8

"@vitest/ui@npm:^9.9.9":
  version: 9.9.9
  resolution: "@vitest/ui@npm:9.9.9"

"vitest@npm:^3.0.0, vitest@npm:^3.2.4":
  version: 3.2.4
  resolution: "vitest@npm:3.2.4"
EOF
cfg "$RV/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn test"}} }
EOF
run_grill "$RV" "$RV/c.json"
expect_finding "t6 vitest: the evidence names vitest and its yarn berry version" \
  T6.testRunners.app "commands.app.testRunners has no entry" "depends on vitest, 3.2.4 (yarn.lock)" \
  "match 2 tracked file(s)"
if grep -qF "9.9.9" <<< "$(_hit T6.testRunners.app)"; then check "t6 vitest: @vitest/ui's version is not read as vitest's" 1
else check "t6 vitest: @vitest/ui's version is not read as vitest's" 0; fi
expect_value "t6 vitest: the value is a vitest-json entry config-lint accepts, extending commands.app.test" \
  T6.testRunners.app vitest-json "yarn test --reporter=json --outputFile={report} --bail=0 {files}" \
  "*.test.ts" "*.spec.tsx" "*.test.mjs" "*.spec.cts"
# Default patterns only: jest's __tests__ directory is not vitest's default.
if jq -e '.when | index(["*__tests__/*.ts"])' <<< "$(_val T6.testRunners.app)" >/dev/null; then
  check "t6 vitest: when holds no jest-only __tests__ pattern" 1
else check "t6 vitest: when holds no jest-only __tests__ pattern" 0; fi
# AC-5: the two other scripts run vitest with their own config; scripts.test is the entry itself.
expect_finding "t6 vitest: second suites are named as not covered" T6.testRunners.app \
  "Not covered by the proposed entry: scripts.test:e2e (\"vitest run -c vitest.e2e.config.ts\"), scripts.test:int (\"vitest --config=vitest.int.ts run\")"
if grep -qF 'scripts.test ("vitest run")' <<< "$(_hit T6.testRunners.app)"; then
  check "t6 vitest: the entry's own script is not a second suite" 1
else check "t6 vitest: the entry's own script is not a second suite" 0; fi
# Existing findings carry no value: the field is the drafting contract of this finding alone.
if [[ -z "$(jq -r '.findings[] | select(.id != "T6.testRunners.app") | select(has("value")) | .id' <<< "$OUT")" ]]; then
  check "t6: no other finding carries a value" 0
else check "t6: no other finding carries a value" 1; fi

# AC-3: the drafted value itself silences the finding — what onboard's re-run sees once it drafts
# it — while an empty array leaves the check off, as run.sh reads it, so the finding stands.
jq --argjson v "$(_val T6.testRunners.app)" '.commands.app.testRunners = [$v]' "$RV/c.json" > "$RV/drafted.json"
run_grill "$RV" "$RV/drafted.json"
expect_no_finding "t6 testRunners set to the drafted value → no finding" T6.testRunners.app
if [[ -z "$(jq -r '.notEvaluated[] | select(.id == "T6.testRunners.app") | .id' <<< "$OUT")" ]]; then
  check "t6 testRunners set → no notEvaluated line either" 0
else check "t6 testRunners set → no notEvaluated line either" 1; fi
cfg "$RV/handset.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn test",
  "testRunners": [{"when": ["*-selftest.sh"], "command": "bash {file}"}]}} }
EOF
run_grill "$RV" "$RV/handset.json"
expect_no_finding "t6 any non-empty testRunners → no finding" T6.testRunners.app
cfg "$RV/empty.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn test", "testRunners": []}} }
EOF
run_grill "$RV" "$RV/empty.json"
expect_finding "t6 an empty testRunners array is off → the finding fires" T6.testRunners.app "has no entry"

# AC-1, the direct form under yarn v1: scripts.test is the bare `vitest` watcher, so the entry
# calls `yarn vitest run` itself. A v1 lockfile quotes its version.
RV1="$(mkrepo t6-vitest-v1 src/a.test.ts)"
cat > "$RV1/package.json" <<'EOF'
{ "name": "v1", "scripts": { "test": "vitest", "unit": "NODE_ENV=test npx vitest run",
    "ci": "tsc && vitest run", "rep": "vitest run --reporter=verbose" },
  "dependencies": { "vitest": "^1.6.0" } }
EOF
cat > "$RV1/yarn.lock" <<'EOF'
# THIS IS AN AUTOGENERATED FILE. DO NOT EDIT THIS FILE DIRECTLY.
# yarn lockfile v1


"@vitest/expect@1.6.0":
  version "1.6.0"

vitest@^1.6.0:
  version "1.6.1"
EOF
cfg "$RV1/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn test"}} }
EOF
run_grill "$RV1" "$RV1/c.json"
expect_finding "t6 vitest v1: the evidence names the yarn v1 version" T6.testRunners.app \
  "depends on vitest, 1.6.1 (yarn.lock)" 'scripts.test = "vitest", which is not one plain run of vitest'
expect_value "t6 vitest v1: a watcher script gives the direct form" T6.testRunners.app vitest-json \
  "yarn vitest run --reporter=json --outputFile={report} --bail=0 {files}" "*.test.ts"
# A leading VAR=value and an npx wrapper are stripped: the script body is still one vitest run.
cfg "$RV1/unit.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn unit"}} }
EOF
run_grill "$RV1" "$RV1/unit.json"
expect_value "t6 vitest: VAR=value and npx are stripped → the configured form" T6.testRunners.app vitest-json \
  "yarn unit --reporter=json --outputFile={report} --bail=0 {files}"
# A chained body, and a body that already sets a reporter, are not one plain run → the direct form.
for t6s in ci rep; do
  cfg "$RV1/$t6s.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn $t6s"}} }
EOF
  run_grill "$RV1" "$RV1/$t6s.json"
  expect_value "t6 vitest: scripts.$t6s is not one plain run → the direct form" T6.testRunners.app vitest-json \
    "yarn vitest run --reporter=json --outputFile={report} --bail=0 {files}"
done

# AC-1 under pnpm (a v9 lockfile), with no configured test command: the direct form through
# `pnpm exec`. A vitest.config.ts and a vite.config.ts with a test: block raise the caveat.
RVP="$(mkrepo t6-vitest-pnpm src/x.test.mts)"
cat > "$RVP/package.json" <<'EOF'
{ "name": "vp", "scripts": {}, "devDependencies": { "vitest": "^2.1.0" } }
EOF
cat > "$RVP/pnpm-lock.yaml" <<'EOF'
lockfileVersion: '9.0'

importers:

  .:
    devDependencies:
      vitest:
        specifier: ^2.1.0
        version: 2.1.8(@types/node@22.0.0)

packages:

  '@vitest/pretty-format@2.1.8':
    resolution: {integrity: sha512-x}

  vitest@2.1.8:
    resolution: {integrity: sha512-y}
EOF
: > "$RVP/vitest.config.ts"
printf 'export default defineConfig({\n  test: { environment: "jsdom" },\n})\n' > "$RVP/vite.config.ts"
cfg "$RVP/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$RVP" "$RVP/c.json"
expect_finding "t6 vitest pnpm: version, caveat and the unset test command" T6.testRunners.app \
  "depends on vitest, 2.1.8 (pnpm-lock.yaml)" "commands.app.test is not set" \
  "Runner config: vitest.config.ts, vite.config.ts (a test: block)" "match 1 tracked file(s)"
expect_value "t6 vitest pnpm: the direct form calls pnpm exec" T6.testRunners.app vitest-json \
  "pnpm exec vitest run --reporter=json --outputFile={report} --bail=0 {files}" "*.test.mts"
# A vite.config with no test: block configures no tests, so it raises no caveat.
printf 'export default defineConfig({ plugins: [] })\n' > "$RVP/vite.config.ts"
rm -f "$RVP/vitest.config.ts"
run_grill "$RVP" "$RVP/c.json"
if grep -qF "Runner config" <<< "$(_hit T6.testRunners.app)"; then
  check "t6 vitest: a vite.config with no test: block raises no caveat" 1
else check "t6 vitest: a vite.config with no test: block raises no caveat" 0; fi

# D-6: the default pattern matches no tracked file → the finding fires with NO value, and says the
# globs must come from the operator. No lockfile → npx, and the version is unresolved.
RVZ="$(mkrepo t6-vitest-zero test/foo_test.ts src/a.ts)"
cat > "$RVZ/package.json" <<'EOF'
{ "name": "vz", "scripts": { "test": "vitest run" }, "devDependencies": { "vitest": "^3.0.0" } }
EOF
cfg "$RVZ/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "npm test"}} }
EOF
run_grill "$RVZ" "$RVZ/c.json"
expect_finding "t6 zero matches: fires, the globs come from the operator" T6.testRunners.app \
  "version unresolved: no yarn.lock" "match 0 tracked file(s)" "its when globs have to come from you" \
  "npm test -- --reporter=json --outputFile={report} --bail=0 {files}"
if [[ -z "$(_val T6.testRunners.app)" ]]; then check "t6 zero matches: the finding carries no value" 0
else check "t6 zero matches: the finding carries no value" 1; fi

# AC-2: jest behind npm with a v3 package-lock.json. `npm test` runs scripts.test, which IS jest,
# so the entry extends it with `--`. jest-cli sits beside it with another version. The "jest" key
# in package.json raises the caveat, and scripts.test:it runs jest with -c (AC-5).
RJ="$(mkrepo t6-jest src/__tests__/a.ts src/b.spec.js src/c.test.jsx lib/d.js)"
cat > "$RJ/package.json" <<'EOF'
{ "name": "j", "scripts": { "test": "jest --ci", "test:it": "jest -c jest.it.config.js", "build": "tsc" },
  "devDependencies": { "jest": "^29.7.0" }, "jest": { "testEnvironment": "node" } }
EOF
cat > "$RJ/package-lock.json" <<'EOF'
{ "name": "j", "lockfileVersion": 3, "requires": true,
  "packages": { "": { "devDependencies": { "jest": "^29.7.0" } },
    "node_modules/jest": { "version": "29.7.0" },
    "node_modules/jest-cli": { "version": "29.6.0" } } }
EOF
cfg "$RJ/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "npm test"}} }
EOF
run_grill "$RJ" "$RJ/c.json"
expect_finding "t6 jest: the evidence names jest, its package-lock version, the caveat and the count" \
  T6.testRunners.app "depends on jest, 29.7.0 (package-lock.json)" \
  "Runner config: the \"jest\" key in package.json" "match 3 tracked file(s)"
expect_value "t6 jest: the value is a jest-json entry config-lint accepts, with -- for npm" \
  T6.testRunners.app jest-json "npm test -- --json --outputFile={report} --runTestsByPath --bail=0 {files}" \
  "*.test.ts" "*.spec.js" "*__tests__/*.ts" "*__tests__/*.cjs"
expect_finding "t6 jest: a -c suite is named as not covered" T6.testRunners.app \
  "Not covered by the proposed entry: scripts.test:it (\"jest -c jest.it.config.js\")"

# AC-2 with a v1 package-lock.json, a jest.config.js, and a --watchAll script → the direct form.
RJ1="$(mkrepo t6-jest-v1 src/a.test.js)"
cat > "$RJ1/package.json" <<'EOF'
{ "name": "j1", "scripts": { "test": "jest --watchAll" }, "devDependencies": { "jest": "^27.0.0" } }
EOF
cat > "$RJ1/package-lock.json" <<'EOF'
{ "name": "j1", "lockfileVersion": 1, "dependencies": { "jest": { "version": "27.5.1" } } }
EOF
: > "$RJ1/jest.config.js"
cfg "$RJ1/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "npm run test"}} }
EOF
run_grill "$RJ1" "$RJ1/c.json"
expect_finding "t6 jest v1 lock: version and the jest.config.js caveat" T6.testRunners.app \
  "depends on jest, 27.5.1 (package-lock.json)" "Runner config: jest.config.js"
expect_value "t6 jest: a watcher script gives the direct form through npx" T6.testRunners.app jest-json \
  "npx jest --json --outputFile={report} --runTestsByPath --bail=0 {files}" "*.test.js"

# AC-4: neither runner, both runners, no manifest, and a tree outside git — no finding, and a
# notEvaluated line naming what the grill saw.
RN="$(mkrepo t6-neither src/a.test.ts)"
cat > "$RN/package.json" <<'EOF'
{ "name": "n", "scripts": { "test": "mocha" }, "devDependencies": { "mocha": "^10.0.0", "jest-cli": "^29.0.0" } }
EOF
cfg "$RN/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"test": "yarn test"}} }
EOF
run_grill "$RN" "$RN/c.json"
expect_no_finding "t6 neither runner → no finding" T6.testRunners.app
expect_noteval "t6 neither runner → not evaluated, naming it" T6.testRunners.app "depends on neither vitest nor jest"
cat > "$RN/package.json" <<'EOF'
{ "name": "n", "scripts": {}, "dependencies": { "jest": "^29.0.0" }, "devDependencies": { "vitest": "^3.0.0" } }
EOF
run_grill "$RN" "$RN/c.json"
expect_no_finding "t6 both runners → no finding" T6.testRunners.app
expect_noteval "t6 both runners → not evaluated, naming both" T6.testRunners.app "depends on both vitest and jest"
rm -f "$RN/package.json"
run_grill "$RN" "$RN/c.json"
expect_no_finding "t6 no root package.json → no finding" T6.testRunners.app
expect_noteval "t6 no root package.json → not evaluated" T6.testRunners.app "no readable root package.json"
RNG="$TMP/t6-nongit"; mkdir -p "$RNG/src"; : > "$RNG/src/a.test.ts"
cp "$RVZ/package.json" "$RNG/package.json"
cfg "$RNG/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{}} }
EOF
run_grill "$RNG" "$RNG/c.json"
expect_no_finding "t6 outside a git work tree → no finding" T6.testRunners.app
expect_noteval "t6 outside a git work tree → not evaluated" T6.testRunners.app "not a git work tree"
# D-14: no commands entry the lane reads → no T6 line at all; the entries are reported already.
cfg "$RV/none.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"}, "commands": {"be":{}, "fe":{}} }
EOF
run_grill "$RV" "$RV/none.json"
if [[ -z "$(jq -r '(.findings + .notEvaluated)[] | select(.id | startswith("T6.")) | .id' <<< "$OUT")" ]]; then
  check "t6 no commands entry the lane reads → no T6 line" 0
else check "t6 no commands entry the lane reads → no T6 line" 1; fi

# --- trigger 6: one finding for each JVM build and each subdirectory frontend ----------------
# These run the real detect.sh beside the grill on scratch repos, except the cases where it fails.
T2_ROOT="$R"   # the waiver cases below still read it
MVN_FLAGS="clean test -Dtest={classes} -Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false"
GRADLE_FLAGS="cleanTest test {classes} --continue"
VITEST_FLAGS="--reporter=json --outputFile={report} --bail=0 {files}"
JEST_FLAGS="--json --outputFile={report} --runTestsByPath --bail=0 {files}"
stack_repo() { # $1 label, $2.. tracked files → sets R, with a config that sets no command
  R="$(mkrepo "$@")"
  printf '{ %s, "commands": {"app":{}} }\n' "$STD_HEAD" > "$R/c.json"
}
manifest() { # $1 path under $R, $2 runners, $3 (optional) scripts.test → writes a package.json
  mkdir -p "$R/$(dirname "$1")"
  jq -n --arg r "$2" --arg t "${3:-}" '{devDependencies: ($r | split(" ") | map({(.): "^1.0.0"}) | add // {}),
    scripts: (if $t == "" then {} else {test: $t} end)}' > "$R/$1"
  git -C "$R" add -- "$1"
}
expect_matches() { # $1 label, $2 id, $3.. exactly the tracked files the value's globs match
  local label="$1" id="$2" f g got="" want; shift 2
  want="$(printf '%s\n' "$@")"
  while IFS= read -r f; do
    while IFS= read -r g; do
      # shellcheck disable=SC2254  # $g IS a glob, matched as run.sh matches `when`
      case "$f" in $g) got="${got:+$got$'\n'}$f"; break ;; esac
    done < <(jq -r '.when[]' <<< "$(_val "$id")")
  done < <(git -C "$R" ls-files)
  if [[ "$got" == "$want" ]]; then check "$label" 0; else check "$label (matched: $(tr '\n' ' ' <<< "$got"))" 1; fi
}
expect_no_values() { # $1 label, $2 the ids of the T6 findings, sorted, $3 the count of files without a runner
  local got; got="$(jq -r '[.findings[] | select(.id | startswith("T6."))] | sort_by(.id)
    | "\(map(.id) | join(" "))|\(map(has("value")) | any)"' <<< "$OUT")"
  if [[ "$got" != "$2|false" ]]; then check "$1 (got: $got)" 1; return; fi
  if jq -e --arg n "$3 tracked test file(s) of this repo match no proposed entry" '[.findings[] | select(.id | startswith("T6.")) | .proposal
      | contains($n) and contains("is red on every run") and contains("\"command\":")] | all' <<< "$OUT" >/dev/null; then check "$1" 0
  else check "$1 (a proposal lacks its entry, the count $3 or the red)" 1; jq -r '.findings[] | .proposal' <<< "$OUT" | cut -c1-900; fi
}

# A Maven build at the root, with no wrapper, and one in server/ with its own.
stack_repo t6-mvn-root pom.xml src/test/java/A.java orders/src/test/java/com/x/B.java src/main/java/C.java
run_grill "$R" "$R/c.json"
expect_value "t6 maven root: the entry through the system mvn" T6.testRunners.app.jvm junit-xml "mvn -B -ntp $MVN_FLAGS"
expect_matches "t6 maven root: the globs match the build's and a module's tests" T6.testRunners.app.jvm \
  orders/src/test/java/com/x/B.java src/test/java/A.java
check "t6 maven root: 900 seconds" "$([[ "$(jq '.timeoutSeconds' <<< "$(_val T6.testRunners.app.jvm)")" == 900 ]] && echo 0 || echo 1)"
expect_finding "t6 maven root: the evidence names the build and the count" T6.testRunners.app.jvm \
  "Maven build at the root" "match 2 tracked .java file(s)"
stack_repo t6-mvn-server server/pom.xml server/mvnw server/src/test/java/A.java server/orders/src/test/java/B.java tools/src/test/java/C.java
run_grill "$R" "$R/c.json"
expect_value "t6 maven server/: the entry through its wrapper" T6.testRunners.app.jvm.server junit-xml \
  "server/mvnw -f server/pom.xml -B -ntp $MVN_FLAGS"
expect_matches "t6 maven server/: the globs match nothing outside server/" T6.testRunners.app.jvm.server \
  server/orders/src/test/java/B.java server/src/test/java/A.java

# Gradle at the root and in backend/, with and without a wrapper.
stack_repo t6-gradle-root build.gradle gradlew src/test/java/A.java api/src/test/java/B.java
run_grill "$R" "$R/c.json"
expect_value "t6 gradle root: the entry through its wrapper" T6.testRunners.app.jvm junit-xml "./gradlew $GRADLE_FLAGS"
expect_matches "t6 gradle root: the globs match the build's and a module's tests" T6.testRunners.app.jvm \
  api/src/test/java/B.java src/test/java/A.java
rm "$R/gradlew"
run_grill "$R" "$R/c.json"
expect_value "t6 gradle root: the entry through the system gradle" T6.testRunners.app.jvm junit-xml "gradle $GRADLE_FLAGS"
stack_repo t6-gradle-backend backend/settings.gradle.kts backend/gradlew backend/src/test/java/A.java backend/api/src/test/java/B.java tools/src/test/java/C.java
run_grill "$R" "$R/c.json"
expect_value "t6 gradle backend/: the entry through its wrapper" T6.testRunners.app.jvm.backend junit-xml \
  "backend/gradlew -p backend $GRADLE_FLAGS"
expect_matches "t6 gradle backend/: the globs match nothing outside backend/" T6.testRunners.app.jvm.backend \
  backend/api/src/test/java/B.java backend/src/test/java/A.java
rm "$R/backend/gradlew"
run_grill "$R" "$R/c.json"
expect_value "t6 gradle backend/: the entry through the system gradle" T6.testRunners.app.jvm.backend junit-xml \
  "gradle -p backend $GRADLE_FLAGS"

# A frontend in frontend/, with no root package.json: the script is extended when it is one plain
# run of the runner, and otherwise the runner starts in frontend/.
stack_repo t6-pinned web/src/a.test.ts web/yarn.lock ui/src/a.test.ts ui/pnpm-lock.yaml
manifest web/package.json vitest "vitest run"; manifest ui/package.json jest
for t6b in "web yarn@4.10.3" "ui pnpm@9.12.3"; do
  jq --arg p "${t6b#* }" '.packageManager = $p' "$R/${t6b%% *}/package.json" > "$TMP/pj.json"; cp "$TMP/pj.json" "$R/${t6b%% *}/package.json"
done
PATH="$COREPACK_STUB:$PATH" DETECT_SKIP_COREPACK='' run_grill "$R" "$R/c.json"
expect_value "t6 pinned yarn: a plain test script is extended under the pin" T6.testRunners.app.js.web vitest-json \
  "corepack yarn@4.10.3 --cwd web test $VITEST_FLAGS" "web/*.test.ts"
expect_value "t6 pinned pnpm: the direct call runs under the pin" T6.testRunners.app.js.ui jest-json \
  "corepack pnpm@9.12.3 -C ui exec jest $JEST_FLAGS" "ui/*.test.ts"
stack_repo t6-fe frontend/src/a.test.ts frontend/src/b.spec.tsx tools/c.test.ts
T6_FE=T6.testRunners.app.js.frontend
while IFS='|' read -r fe_lock fe_ext_v fe_dir_v fe_dir_j; do
  rm -f "$R"/frontend/*lock*; [[ "$fe_lock" == none ]] || : > "$R/frontend/$fe_lock"
  manifest frontend/package.json vitest "vitest run"
  run_grill "$R" "$R/c.json"
  expect_value "t6 frontend, $fe_lock: a plain test script is extended" "$T6_FE" vitest-json "$fe_ext_v $VITEST_FLAGS" "frontend/*.test.ts"
  manifest frontend/package.json vitest "tsc && vitest run"
  run_grill "$R" "$R/c.json"
  expect_value "t6 frontend, $fe_lock: any other script gives the direct call" "$T6_FE" vitest-json "$fe_dir_v $VITEST_FLAGS" "frontend/*.spec.tsx"
  manifest frontend/package.json jest
  run_grill "$R" "$R/c.json"
  expect_value "t6 frontend, $fe_lock: jest with no test script" "$T6_FE" jest-json "$fe_dir_j $JEST_FLAGS" "frontend/*__tests__/*.js"
done <<'EOF'
none|npm --prefix frontend run test --|cd frontend && npx vitest run|cd frontend && npx jest
package-lock.json|npm --prefix frontend run test --|cd frontend && npx vitest run|cd frontend && npx jest
yarn.lock|yarn --cwd frontend test|yarn --cwd frontend vitest run|yarn --cwd frontend jest
pnpm-lock.yaml|pnpm -C frontend test|pnpm -C frontend exec vitest run|pnpm -C frontend exec jest
EOF
expect_matches "t6 frontend: the globs match nothing outside frontend/" "$T6_FE" frontend/src/a.test.ts frontend/src/b.spec.tsx
if jq -e '.when | all(startswith("frontend/"))' <<< "$(_val "$T6_FE")" >/dev/null; then check "t6 frontend: each glob starts with frontend/" 0
else check "t6 frontend: each glob starts with frontend/" 1; fi
# The version, the runner config and the second suites come from frontend/, not from the root.
rm -f "$R"/frontend/*lock*
printf '{ "packages": { "node_modules/vitest": { "version": "3.2.4" } } }\n' > "$R/frontend/package-lock.json"
printf '{ "packages": { "node_modules/vitest": { "version": "9.9.9" } } }\n' > "$R/package-lock.json"
: > "$R/frontend/vitest.config.ts"; : > "$R/vitest.workspace.ts"
manifest frontend/package.json vitest "vitest run"
jq '.scripts.e2e = "vitest run -c e2e.config.ts"' "$R/frontend/package.json" > "$TMP/pj.json"; cp "$TMP/pj.json" "$R/frontend/package.json"
run_grill "$R" "$R/c.json"
expect_finding "t6 frontend: the evidence is read in frontend/" "$T6_FE" \
  "frontend/package.json depends on vitest, 3.2.4 (frontend/package-lock.json)" \
  "Runner config: frontend/vitest.config.ts —" "Not covered by the proposed entry: scripts.e2e"
printf '\nvitest@^3.0.0:\n  version "3.1.0"\n' > "$R/frontend/yarn.lock"
run_grill "$R" "$R/c.json"
expect_finding "t6 frontend: the version from frontend/yarn.lock" "$T6_FE" "depends on vitest, 3.1.0 (frontend/yarn.lock)"
rm "$R/frontend/yarn.lock"; printf 'packages:\n\n  vitest@2.1.8:\n' > "$R/frontend/pnpm-lock.yaml"
run_grill "$R" "$R/c.json"
expect_finding "t6 frontend: the version from frontend/pnpm-lock.yaml" "$T6_FE" "depends on vitest, 2.1.8 (frontend/pnpm-lock.yaml)"
# A root package.json that depends on neither gives the frontend its turn, and no line of its own.
manifest package.json ""
run_grill "$R" "$R/c.json"
check "t6 frontend: judged beside a root package.json with no runner" "$([[ -n "$(_val "$T6_FE")" && "$(_nids)" != *"T6."* ]] && echo 0 || echo 1)"
# One that depends on a runner is judged alone, and its globs reach frontend/ already.
manifest package.json vitest
run_grill "$R" "$R/c.json"
expect_value "t6 root runner: only the root one is judged" T6.testRunners.app vitest-json "npx vitest run $VITEST_FLAGS"
expect_noteval "t6 root runner: the frontend gets one line" "$T6_FE" "only the root one is judged"
expect_no_finding "t6 root runner: the frontend gets no finding" "$T6_FE"
# A frontend whose tests sit outside the default pattern: no value, as at the root.
stack_repo t6-fe-zero frontend/test/foo_test.ts src/a.test.ts
manifest frontend/package.json vitest
run_grill "$R" "$R/c.json"
expect_finding "t6 frontend, zero matches: the globs come from the operator" "$T6_FE" "match 0 tracked file(s)" "its when globs have to come from you"
check "t6 frontend, zero matches: no value" "$([[ -z "$(_val "$T6_FE")" ]] && echo 0 || echo 1)"

# A JVM build beside a frontend: both values in one run, a config that holds both passes the lint,
# and the next run is silent.
for t6b in "server pom.xml" "backend build.gradle"; do
  read -r t6dir t6file <<< "$t6b"
  stack_repo "t6-both-$t6dir" "$t6dir/$t6file" "$t6dir/src/test/java/A.java" frontend/src/a.test.ts
  manifest frontend/package.json vitest "vitest run"
  run_grill "$R" "$R/c.json"
  jq --argjson o "$OUT" '.commands.app.testRunners = [$o.findings[] | select(.id | startswith("T6.")) | .value // empty]' "$R/c.json" > "$R/both.json"
  check "t6 $t6file + frontend: the build's entry, then the frontend's" \
    "$([[ "$(jq -r '.commands.app.testRunners | map(.format) | join(" ")' "$R/both.json")" == "junit-xml vitest-json" ]] && echo 0 || echo 1)"
  bash "$LINT" "$R/both.json" >/dev/null 2>&1; check "t6 $t6file + frontend: config-lint accepts both together" $?
  run_grill "$R" "$R/both.json"
  check "t6 $t6file + frontend: the next run has no T6 line" "$([[ "$(_ids)$(_nids)" != *"T6."* ]] && echo 0 || echo 1)"
done

# Test files without a runner: every finding keeps its entry and its count, and none carries a value.
for t6file in pom.xml build.gradle; do
  stack_repo "t6-mixed-$t6file" "$t6file" src/test/java/A.java src/test/kotlin/B.kt src/test/java/C.kt api/src/test/groovy/D.groovy src/main/kotlin/E.kt
  run_grill "$R" "$R/c.json"
  expect_no_values "t6 $t6file with Kotlin and Groovy beside Java: no value" T6.testRunners.app.jvm 3
done
stack_repo t6-undecided server/pom.xml server/src/test/java/A.java frontend/src/a.test.ts frontend/__tests__/b.js web/src/c.test.ts
manifest frontend/package.json "jest vitest"; manifest web/package.json vitest
run_grill "$R" "$R/c.json"
expect_no_values "t6 undecided frontend with tests: no value in any finding" "T6.testRunners.app.js.web T6.testRunners.app.jvm.server" 2
# Both runners at the root: the files of the root and of web/ have no entry, each counted once.
manifest package.json "jest vitest"
run_grill "$R" "$R/c.json"
expect_no_values "t6 undecided root: its files and the frontends' are counted once" T6.testRunners.app.jvm.server 3
stack_repo t6-unread pom.xml src/test/java/A.java frontend/src/a.test.ts
manifest package.json "" "npm --prefix frontend run test"; manifest frontend/package.json vitest "vitest run"
run_grill "$R" "$R/c.json"
expect_no_values "t6 a frontend the root scripts reach, left unread: no value" T6.testRunners.app.jvm 1
stack_repo t6-root-kotlin pom.xml src/test/kotlin/A.kt web/a.test.ts
manifest package.json vitest
run_grill "$R" "$R/c.json"
expect_no_values "t6 Kotlin-only build beside a root runner: the root finding has no value" T6.testRunners.app 1
# A root vitest entry does not match the files that only jest would run. With a root test script,
# detect.sh does not list the frontend.
for t6s in "" "vitest run"; do
  stack_repo "t6-root-vitest-fe-jest${t6s:+-unread}" src/a.test.ts frontend/src/c.test.ts frontend/__tests__/b.js
  manifest package.json vitest "$t6s"
  for t6b in jest "jest vitest"; do
    manifest frontend/package.json "$t6b"
    run_grill "$R" "$R/c.json"
    expect_no_values "t6 a root vitest (script '$t6s') beside a frontend with $t6b: its __tests__ file has no runner" T6.testRunners.app 1
  done
  manifest frontend/package.json vitest
  run_grill "$R" "$R/c.json"
  check "t6 a root vitest (script '$t6s') beside a vitest frontend: the value stays" "$([[ -n "$(_val T6.testRunners.app)" ]] && echo 0 || echo 1)"
done
stack_repo t6-unread-jvm pom.xml src/test/java/A.java web/a.test.ts frontend/__tests__/b.js packages/api/__tests__/c.js packages/ui/__tests__/d.js
manifest package.json vitest "vitest run"; manifest frontend/package.json jest
manifest packages/api/package.json jest; manifest packages/ui/package.json vitest
run_grill "$R" "$R/c.json"
expect_no_values "t6 unread packages at any depth, beside a build: each is counted" "T6.testRunners.app T6.testRunners.app.jvm" 3
# A package whose tests all sit outside the default pattern has a finding with no value of its own.
# Drafting the build's entry alone would leave those tests red and silence that finding.
expect_outside() { # $1 label, $2 the count, $3 the id of the build's finding, $4 the id of the package's
  expect_finding "$1: the build's finding gives the count" "$3" "$2 tracked test file(s) of this repo match no proposed entry"
  check "$1: neither finding has a value" "$([[ -z "$(_val "$3")$(_val "$4")" ]] && echo 0 || echo 1)"
}
T6_SERVER=T6.testRunners.app.jvm.server
for t6b in "vitest|test/foo_test.ts" "jest|test/foo.ts" "vitest|src/fooSpec.js" "jest|specs/app.e2e-spec.ts" "vitest|src/__tests__/a.ts"; do
  t6r="${t6b%%|*}"; t6file="${t6b#*|}"
  stack_repo "t6-outside-$t6r-$(basename "$t6file")" server/pom.xml server/src/test/java/A.java "frontend/$t6file" frontend/src/a.ts
  manifest frontend/package.json "$t6r"
  run_grill "$R" "$R/c.json"
  expect_outside "t6 a build beside a $t6r frontend with only $t6file" 1 "$T6_SERVER" "$T6_FE"
done
stack_repo t6-outside-root server/pom.xml server/src/test/java/A.java test/foo_test.ts src/a.ts
manifest package.json vitest "vitest run"
run_grill "$R" "$R/c.json"
expect_outside "t6 a build beside a root vitest with only test/foo_test.ts" 1 "$T6_SERVER" T6.testRunners.app
stack_repo t6-outside-undecided server/pom.xml server/src/test/java/A.java frontend/test/foo.ts
for t6b in "jest vitest" mocha; do
  manifest frontend/package.json "$t6b"
  run_grill "$R" "$R/c.json"
  expect_outside "t6 a build beside a frontend with $t6b and only test/foo.ts" 1 "$T6_SERVER" "$T6_FE"
done
# A frontend with some tests in the default pattern: a file whose name says it is a test still counts.
stack_repo t6-outside-mixed server/pom.xml server/src/test/java/A.java frontend/src/a.test.ts frontend/test/foo_test.ts frontend/test/render.ts
manifest frontend/package.json vitest
run_grill "$R" "$R/c.json"
expect_no_values "t6 a frontend with foo_test.ts beside a.test.ts: no value" "T6.testRunners.app.js.frontend $T6_SERVER" 1
# The root's second suite is named in the evidence, as before, and holds nothing back.
stack_repo t6-outside-second-suite src/a.spec.ts test/app.e2e-spec.ts
manifest package.json jest "jest"
run_grill "$R" "$R/c.json"
check "t6 a root jest with app.e2e-spec.ts beside a.spec.ts: the value stays" "$([[ -n "$(_val T6.testRunners.app)" ]] && echo 0 || echo 1)"
# Setup files, mocks, fixtures and types are not tests.
stack_repo t6-outside-none server/pom.xml server/src/test/java/A.java frontend/src/test/setup.ts frontend/test/mocks/api.ts \
  frontend/test/fixtures/a.js frontend/test/globals.d.ts frontend/src/latest.ts frontend/src/contest.js
manifest frontend/package.json vitest
run_grill "$R" "$R/c.json"
check "t6 a build beside a frontend with only test support files: the build keeps its value" "$([[ -n "$(_val "$T6_SERVER")" ]] && echo 0 || echo 1)"
# A listed frontend, a nested jest package in it, and one in a directory that detect.sh skips by name.
stack_repo t6-nested frontend/src/a.test.ts frontend/packages/x/__tests__/b.js e2e/c.test.ts
manifest frontend/package.json vitest; manifest frontend/packages/x/package.json jest; manifest e2e/package.json jest
run_grill "$R" "$R/c.json"
expect_no_values "t6 a nested jest package and a skipped one beside a vitest frontend: both are counted" "$T6_FE" 2
# A package that names no runner says nothing about its files, and neither does a fixture project.
stack_repo t6-not-packages frontend/src/a.test.ts e2e/login.spec.ts frontend/__fixtures__/app/__tests__/b.js
manifest frontend/package.json vitest; manifest e2e/package.json playwright; manifest frontend/__fixtures__/app/package.json jest
run_grill "$R" "$R/c.json"
check "t6 a playwright package and a fixture project beside a vitest frontend: the value stays" "$([[ -n "$(_val "$T6_FE")" ]] && echo 0 || echo 1)"
# The proposed globs reach src/test/java/ only, so the tests of another source set have no runner.
for t6file in pom.xml build.gradle; do
  stack_repo "t6-source-sets-$t6file" "backend/$t6file" backend/src/test/java/A.java backend/src/integrationTest/java/OrderIT.java \
    backend/api/src/functional-test/kotlin/F.kt backend/src/it/java/G.java
  run_grill "$R" "$R/c.json"
  expect_no_values "t6 $t6file with other test source sets: no value" T6.testRunners.app.jvm.backend 3
  stack_repo "t6-source-sets-only-$t6file" "$t6file" src/integrationTest/java/OrderIT.java
  run_grill "$R" "$R/c.json"
  expect_noteval "t6 $t6file with only an integrationTest source set: not evaluated, with the count" T6.testRunners.app.jvm "has 1 tracked test file(s)"
  stack_repo "t6-not-test-sets-$t6file" "$t6file" src/test/java/A.java src/testFixtures/java/Fix.java src/integrationTest/resources/logback.groovy \
    src/it/sample/src/main/java/S.java src/latest/java/L.java src/jmh/java/J.java
  run_grill "$R" "$R/c.json"
  check "t6 $t6file with fixtures, resources, sample projects and non-test sets: the value stays" \
    "$([[ -n "$(_val T6.testRunners.app.jvm)" ]] && echo 0 || echo 1)"
done
# Resources are not test files, a fixture project with its own src/test/java included.
for t6file in pom.xml build.gradle; do
  stack_repo "t6-resources-$t6file" "server/$t6file" server/src/test/java/A.java server/src/test/resources/logback-test.groovy \
    server/api/src/test/resources/fixtures/src/test/java/Input.java frontend/src/a.test.ts
  manifest frontend/package.json vitest
  run_grill "$R" "$R/c.json"
  check "t6 $t6file with resources beside Java: both values stay" \
    "$([[ -n "$(_val "$T6_FE")" && -n "$(_val T6.testRunners.app.jvm.server)" ]] && echo 0 || echo 1)"
  expect_finding "t6 $t6file with resources beside Java: only the test is counted" T6.testRunners.app.jvm.server "match 1 tracked .java file(s) of its 1 "
  stack_repo "t6-resources-kotlin-$t6file" "$t6file" src/test/java/A.java src/test/kotlin/B.kt src/test/resources/fixtures/src/test/java/Input.java
  run_grill "$R" "$R/c.json"
  expect_no_values "t6 $t6file with resources beside Kotlin: only the Kotlin test is counted" T6.testRunners.app.jvm 1
  stack_repo "t6-resources-only-$t6file" "$t6file" src/test/resources/logback-test.groovy
  run_grill "$R" "$R/c.json"
  expect_noteval "t6 $t6file with only resources: no test file" T6.testRunners.app.jvm "has no tracked test file"
done
# A file only jest would run does not count against a vitest frontend.
stack_repo t6-vitest-tests-dir server/pom.xml server/src/test/java/A.java frontend/src/a.test.ts frontend/__tests__/helper.ts
manifest frontend/package.json vitest
run_grill "$R" "$R/c.json"
check "t6 a __tests__ file with no suffix beside vitest: both values stay" \
  "$([[ -n "$(_val "$T6_FE")" && -n "$(_val T6.testRunners.app.jvm.server)" ]] && echo 0 || echo 1)"

# No entry to propose: one line each, and the other stack still gets its finding.
for t6file in pom.xml build.gradle; do
  stack_repo "t6-kotlin-$t6file" "server/$t6file" server/src/test/kotlin/A.kt server/src/test/kotlin/B.kt frontend/src/a.test.ts
  manifest frontend/package.json vitest
  run_grill "$R" "$R/c.json"
  expect_noteval "t6 $t6file with only Kotlin tests: not evaluated, with the count" T6.testRunners.app.jvm.server "has 2 tracked test file(s)"
  expect_noteval "t6 $t6file with only Kotlin tests: says who runs them" T6.testRunners.app.jvm.server "stay on an exit runner that you write"
  expect_no_finding "t6 $t6file with only Kotlin tests: no finding" T6.testRunners.app.jvm.server
  expect_finding "t6 $t6file with only Kotlin tests: the frontend still gets its finding" "$T6_FE" "match 1 tracked file(s)"
  stack_repo "t6-untested-$t6file" "server/$t6file" server/src/main/java/A.java frontend/src/a.test.ts
  manifest frontend/package.json vitest
  run_grill "$R" "$R/c.json"
  expect_noteval "t6 $t6file with no tests: not evaluated, and says so" T6.testRunners.app.jvm.server "has no tracked test file"
  check "t6 $t6file with no tests: the frontend keeps its value" "$([[ -n "$(_val "$T6_FE")" ]] && echo 0 || echo 1)"
done
stack_repo t6-fe-undecided server/pom.xml server/src/test/java/A.java
for t6b in "jest vitest|depends on both vitest and jest" "mocha|depends on neither vitest nor jest"; do
  manifest frontend/package.json "${t6b%%|*}"
  run_grill "$R" "$R/c.json"
  expect_noteval "t6 frontend with ${t6b%%|*}: one line with the reason" "$T6_FE" "frontend/package.json ${t6b#*|}"
  expect_no_finding "t6 frontend with ${t6b%%|*}: no finding" "$T6_FE"
  check "t6 frontend with ${t6b%%|*}, no tests: the build keeps its value" "$([[ -n "$(_val T6.testRunners.app.jvm.server)" ]] && echo 0 || echo 1)"
done

# When detection does not work, the root proposal stays and one line says what was not inspected.
mkdir -p "$TMP/alone" "$TMP/broken" "$TMP/garbled"
for t6d in alone broken garbled; do cp "$GRILL" "$TMP/$t6d/config-grill.sh"; done
printf '#!/bin/sh\nexit 3\n' > "$TMP/broken/detect.sh"
printf '#!/bin/sh\necho "not json"\n' > "$TMP/garbled/detect.sh"
stack_repo t6-no-detect src/a.test.ts server/pom.xml server/src/test/kotlin/A.kt
manifest package.json vitest "vitest run"
for t6b in "alone|there is no detect.sh" "broken|detect.sh exited 3" "garbled|could not be read"; do
  GRILL="$TMP/${t6b%%|*}/config-grill.sh" run_grill "$R" "$R/c.json"
  check "t6 detection ${t6b%%|*}: exits 0 (rc=$RC)" "$RC"
  expect_noteval "t6 detection ${t6b%%|*}: one line names what was not inspected" T6.testRunners.app.stacks "${t6b#*|}"
  expect_value "t6 detection ${t6b%%|*}: the root proposal keeps its value" T6.testRunners.app vitest-json "npx vitest run $VITEST_FLAGS"
done
stack_repo t6-below sub/src/a.test.ts sub/server/pom.xml sub/server/src/test/kotlin/A.kt
manifest sub/package.json vitest "vitest run"
run_grill "$R/sub" "$R/c.json"
check "t6 a root below the git top level: exits 0 (rc=$RC)" "$RC"
expect_noteval "t6 a root below the git top level: one line" T6.testRunners.app.stacks "which is not this root"
expect_value "t6 a root below the git top level: the root proposal keeps its value" T6.testRunners.app vitest-json "npx vitest run $VITEST_FLAGS"

# No call leaves the machine: gh, claude and git are recorded, and git still runs. The origin has no
# local HEAD ref, which is where detect.sh would ask the remote.
mkdir -p "$TMP/calls"; REAL_GIT="$(command -v git)"
for t6b in gh claude; do printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$t6b" "$TMP/calls.log" > "$TMP/calls/$t6b"; done
printf '#!/bin/sh\necho "git $*" >> "%s"\nexec "%s" "$@"\n' "$TMP/calls.log" "$REAL_GIT" > "$TMP/calls/git"
chmod +x "$TMP"/calls/*
stack_repo t6-offline pom.xml src/test/java/A.java
git -C "$R" remote add origin https://github.invalid/acme/x.git
: > "$TMP/calls.log"
PATH="$TMP/calls:$PATH" run_grill "$R" "$R/c.json"
check "t6 offline: the build is still proposed" "$([[ -n "$(_val T6.testRunners.app.jvm)" ]] && echo 0 || echo 1)"
check "t6 offline: git was recorded" "$(grep -q '^git ' "$TMP/calls.log"; echo $?)"
if grep -E '^(gh|claude) |ls-remote' "$TMP/calls.log"; then check "t6 offline: no gh, claude or git ls-remote call" 1
else check "t6 offline: no gh, claude or git ls-remote call" 0; fi

# A directory name with a space: a shell runs the command there, and the globs hold the plain name.
stack_repo t6-space "my api/build.gradle" "my api/src/test/java/A.java" "my server/pom.xml" "my server/src/test/java/B.java" "my app/src/a.test.ts"
manifest "my app/package.json" vitest "vitest run"
mkdir -p "$TMP/say"
# shellcheck disable=SC2016  # the stub's own text
printf '#!/bin/sh\nprintf "%%s:" "${PWD##*/}"\nprintf "[%%s]" "$@"\n' > "$TMP/say/npm"
chmod +x "$TMP/say/npm"; cp "$TMP/say/npm" "$TMP/say/npx"
cp "$TMP/say/npm" "$R/my api/gradlew"; cp "$TMP/say/npm" "$R/my server/mvnw"
expect_shell() { # $1 label, $2 id, $3 the start of what the called program says: its directory and its words
  local got; got="$(cd "$R" && PATH="$TMP/say:$PATH" bash -c "$(jq -r '.command // "echo none"' <<< "$(_val "$2")")" 2>&1)"
  if [[ "$got" == "$3"* ]]; then check "$1" 0; else check "$1 (got: $got)" 1; fi
}
run_grill "$R" "$R/c.json"
expect_shell "t6 my api: a shell gives gradle the directory as one word" "T6.testRunners.app.jvm.my api" "t6-space:[-p][my api][cleanTest][test]"
expect_shell "t6 my server: a shell gives maven the pom as one word" "T6.testRunners.app.jvm.my server" "t6-space:[-f][my server/pom.xml][-B][-ntp][clean][test]"
expect_shell "t6 my app: a shell gives npm the directory as one word" "T6.testRunners.app.js.my app" "t6-space:[--prefix][my app][run][test][--][--reporter=json]"
expect_command() { # $1 label, $2 id, $3 the start of the proposed command
  local got; got="$(jq -r '.command // ""' <<< "$(_val "$2")")"
  if [[ "$got" == "$3"* && "$got" != *\\* ]]; then check "$1" 0; else check "$1 (got: $got)" 1; fi
}
expect_command "t6 my api: gradle in double quotes" "T6.testRunners.app.jvm.my api" '"my api/gradlew" -p "my api" cleanTest test'
expect_command "t6 my server: maven in double quotes" "T6.testRunners.app.jvm.my server" '"my server/mvnw" -f "my server/pom.xml" -B -ntp clean test'
expect_command "t6 my app: npm in double quotes" "T6.testRunners.app.js.my app" 'npm --prefix "my app" run test -- '
expect_matches "t6 my api: the globs match its test" "T6.testRunners.app.jvm.my api" "my api/src/test/java/A.java"
expect_matches "t6 my server: the globs match its test" "T6.testRunners.app.jvm.my server" "my server/src/test/java/B.java"
expect_matches "t6 my app: the globs match its test" "T6.testRunners.app.js.my app" "my app/src/a.test.ts"
manifest "my app/package.json" vitest
run_grill "$R" "$R/c.json"
expect_shell "t6 my app: the direct call starts in the directory" "T6.testRunners.app.js.my app" "my app:[vitest][run][--reporter=json]"
expect_command "t6 my app: the direct call in double quotes" "T6.testRunners.app.js.my app" 'cd "my app" && npx vitest run '

# A configured test command that joins commands: the flags would land on the last one.
stack_repo t6-joined src/a.test.ts
manifest package.json vitest "vitest run"; : > "$R/yarn.lock"
while IFS= read -r t6cmd; do
  jq --arg t "$t6cmd" '.commands.app.test = $t' "$R/c.json" > "$R/joined.json"
  run_grill "$R" "$R/joined.json"
  expect_value "t6 joined, $t6cmd: the runner is called directly" T6.testRunners.app vitest-json "yarn vitest run $VITEST_FLAGS"
  expect_finding "t6 joined, $t6cmd: the evidence says why" T6.testRunners.app "joins several commands, so it is not extended"
done <<'EOF'
yarn test && ./mvnw test
yarn test || true
yarn test; ./mvnw test
yarn test | tee out.log
EOF
R="$T2_ROOT"

# --- findings are advisory: nothing in the config suppresses one -----------------------------
# The opt-out key left the config, so a leftover `grillWaivers` entry is inert — it must neither
# error nor silence the finding it names — and no proposal may point a consumer at it.
cat > "$R/package.json" <<'EOF'
{ "name": "t2-web-default", "scripts": {} }
EOF
cfg "$R/waived.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint"}},
  "grillWaivers": {
    "T2.webComponentGlobs": "no web-component surface in this repo",
    "T5.missing-script.app.lint": "no lint script yet; tracked in the backlog" } }
EOF
run_grill "$R" "$R/waived.json"
check "leftover grillWaivers: grill still exits 0 (rc=$RC)" "$([[ "$RC" -eq 0 ]] && echo 0 || echo 1)"
expect_finding "leftover grillWaivers: T2.webComponentGlobs is not suppressed" T2.webComponentGlobs "matches 0"
expect_finding "leftover grillWaivers: T5.missing-script.app.lint is not suppressed" T5.missing-script.app.lint "no scripts.lint"
if [[ -z "$(jq -r '.findings[] | select((.proposal + .evidence) | test("grillWaivers|waive")) | .id' <<< "$OUT")" ]]; then
  check "no proposal offers a waiver" 0
else
  check "a proposal still offers a waiver" 1
fi

# --- trigger 7: a JVM build that no configured check runs ----------------------------------
# A Maven build beside a root package.json whose checks are all npm scripts: the gap is named.
R="$(mkrepo t7-bundled pom.xml package.json src/main/java/App.java)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_finding "t7: a tracked pom.xml with only npm checks is named" T7.jvm-build.app "(pom.xml)" "calls Maven or Gradle" "./mvnw -B -ntp test"

# A subdirectory Gradle build that a check runs through its wrapper: no finding.
R="$(mkrepo t7-covered backend/build.gradle backend/gradlew package.json)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"backend/gradlew -p backend test && npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a check that runs the backend/ Gradle build is enough" T7.jvm-build.app

# The same through a quoted wrapper path.
R="$(mkrepo t7-quoted "my api/build.gradle" "my server/pom.xml")"
while IFS= read -r t7cmd; do
  jq -n --arg t "$t7cmd" "{ $STD_HEAD, commands: {app: {lint: null, typecheck: null, test: \$t, format: null}} }" > "$R/c.json"
  run_grill "$R" "$R/c.json"
  expect_no_finding "t7: $t7cmd is enough" T7.jvm-build.app
done <<'EOF'
"my api/gradlew" -p "my api" test
"my server/mvnw" -f "my server/pom.xml" test
'my api/gradlew' -p 'my api' test
EOF

# A React Native shape: android/ is an Android Gradle build, not a JVM backend, so a JS-only config is fine.
R="$(mkrepo t7-android package.json android/build.gradle android/settings.gradle android/gradlew)"
cp "$HERE/detect-fixtures/build-android-root.gradle" "$R/android/build.gradle"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: an Android Gradle build in android/ is not a JVM backend" T7.jvm-build.app
if [[ -z "$(jq -r '.notEvaluated[] | select(.id=="T7.jvm-build.app") | .id' <<< "$OUT")" ]]; then check "t7: and it is not reported either" 0; else check "t7: android/ reported as not evaluated" 1; fi

# A check that runs make may reach the build: reported as not evaluated, never flagged.
R="$(mkrepo t7-make pom.xml Makefile)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":null,"typecheck":null,"test":"make test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a make check is not flagged" T7.jvm-build.app
expect_noteval "t7: a make check is reported as not evaluated" T7.jvm-build.app "runs make or a script"

# A JS-only repo: no finding.
R="$(mkrepo t7-js-only package.json src/index.ts)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a repo with no JVM build file" T7.jvm-build.app

# --- AC-1: exit codes ----------------------------------------------------------------------
run_grill "$R" "$R/nope.json"
check "exit 3 on a missing config path (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
printf 'not json' > "$R/bad.json"
run_grill "$R" "$R/bad.json"
check "exit 3 on a non-JSON config (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
RC=0; bash "$GRILL" >/dev/null 2>&1 || RC=$?
check "exit 3 with no arguments (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
RC=0; OUT="$(bash "$GRILL" "$R2" "$R2/c.json" 2>/dev/null)" || RC=$?
if [[ "$RC" -eq 0 ]] && jq -e '(.findings | type == "array") and (.notEvaluated | type == "array")
                               and (keys | sort) == ["findings","notEvaluated"]' <<< "$OUT" >/dev/null; then
  check "envelope: two arrays, exit 0, on a clean repo" 0
else
  check "envelope: two arrays, exit 0, on a clean repo (rc=$RC)" 1
fi
# The envelope carries no `unadopted` key: that severity has no producer.
if jq -e 'has("unadopted") | not' <<< "$OUT" >/dev/null; then
  check "envelope: no unadopted key" 0
else
  check "envelope: unadopted key still present" 1
fi

# --- AC-1: no emitted string names a mechanism the default lane does not execute ------------
# The oracle for the whole envelope, and a lint over shell SOURCE rather than a prose-presence
# guard: it enumerates the strings that can reach findings[]/notEvaluated[] and
# denies a fixed token list in them. Per-check assertions cannot do this job — they can only
# pin the strings someone remembered to pin, and the defect class here is a remediation nobody
# re-read after the lane it named stopped running.
#
# ENUMERATION starts at the emitting call sites — add_finding, add_noteval, plus
# t2_key, which forwards its benefit sentence into a proposal — captures each full statement
# including backslash continuations, then closes over the variable assignments and function
# bodies those statements reference, repeating until nothing new is pulled in. The closure is
# what reaches $ev / $pr / $mut_desc, whose literals live away from the call site; a call-site
# scan without it would read green on half the emitted prose.
#
# COMMENTS ARE NEVER CAPTURED, deliberately. They legitimately describe the other lane's runtime
# semantics, and a whole-file grep would ban explaining the very thing the emitted text must not
# promise. The comment-immunity control below is what holds that line.
#
# DENY-LIST, and the whole of it — there are no per-finding exemptions, because after the
# rewords no correct string needs one:
#   [Ss]tage[ -][0-9] , stages/[0-9] , milestone , receipt   retired-lane phrasing
#   visualCapture / visual capture / screenshot   the dropped capture capability
#   grillWaivers                                  the retired opt-out key
DENY_RE='[Ss]tage[ -][0-9]|stages/[0-9]|[Mm]ilestone|receipt|[Vv]isual[ -][Cc]apture|visualCapture|screenshot|grillWaivers'
SINK_RE='(^|[^A-Za-z0-9_])(add_finding|add_noteval)[[:space:]]'

emitted_corpus() { # $1 = a config-grill.sh source path → every string that can reach the envelope
  local src="$1" corpus prev pulled n round=0
  corpus="$(awk '
    /(^|[^A-Za-z0-9_])(add_finding|add_noteval|t2_key)[[:space:]]/ { cap = 1 }
    cap { print; if ($0 !~ /\\[[:space:]]*$/) { cap = 0 } }
  ' "$src")"
  prev=""
  while [[ "$corpus" != "$prev" && "$round" -lt 8 ]]; do
    prev="$corpus"
    round=$((round + 1))
    pulled=""
    while IFS= read -r n; do
      [[ -n "$n" ]] || continue
      pulled="$pulled
$(grep -E "(^|[[:space:]])(local[[:space:]]+)?$n=" "$src" 2>/dev/null)
$(awk -v f="$n" 'index($0, f "() {") == 1 { inf = 1 } inf { print } inf && /^\}/ { inf = 0 }' "$src")"
    done <<< "$(grep -oE '[$]\{?[A-Za-z_][A-Za-z0-9_]*|[$]\([a-z_][a-z0-9_]*' <<< "$corpus" \
                | sed 's/^[$][{(]*//' | sort -u)"
    corpus="$(printf '%s\n%s\n' "$corpus" "$pulled" \
              | grep -vE '^[[:space:]]*(#|$)' | sort -u)"
  done
  printf '%s\n' "$corpus"
}

CORPUS="$(emitted_corpus "$GRILL")"

# Control 1 — CLOSURE. Every emitting call site in the source is in the corpus. An enumerator
# that quietly captured half the file would otherwise report "no banned tokens" just as
# convincingly. Compared as DISTINCT statement texts, since the corpus is deduplicated and two
# T5 non-evaluation calls are byte-identical — a text lint's unit is the text, not the line.
declared="$(grep -vE '^[[:space:]]*#' "$GRILL" | grep -E "$SINK_RE" | sort -u)"
missing="$(comm -23 <(printf '%s\n' "$declared") <(grep -E "$SINK_RE" <<< "$CORPUS" | sort -u))"
n_declared="$(grep -c . <<< "$declared")"
if [[ "$n_declared" -gt 0 && -z "$missing" ]]; then
  check "oracle closure: all $n_declared distinct emitting call sites captured" 0
else
  check "oracle closure: $n_declared call sites declared, uncaptured: $(grep -c . <<< "$missing")" 1
  awk '{print "      " $0}' <<< "$missing" | head -3
fi

# Control 2 — SENTINELS, one per capture arm. The first is a literal sitting at a call site; the
# second lives on an `ev=` assignment inside t2_key and is reachable ONLY through the variable
# closure, so losing that arm fails here rather than passing quietly.
for sentinel in "so this one cannot be anything else" "matches 0 of the repo"; do
  if grep -qF -- "$sentinel" <<< "$CORPUS"; then
    check "oracle sentinel present: '$sentinel'" 0
  else
    check "oracle sentinel MISSING (corpus is not what it claims): '$sentinel'" 1
  fi
done

# The assertion itself.
deny_hits="$(grep -nE "$DENY_RE" <<< "$CORPUS")"
if [[ -z "$deny_hits" ]]; then
  check "AC-1: no emitted string names a mechanism the default lane does not execute" 0
else
  check "AC-1: an emitted string names a non-default-lane mechanism" 1
  awk '{print "      " $0}' <<< "$deny_hits" | head -5
fi

# Control 3 — MUTANTS. One at a direct call-site literal, one at an indirect (`ev=`) literal, so
# neither arm can rot into decoration. Both must be CAUGHT.
mutate() { # $1 label, $2 sed script, $3 expect: catch|clean
  local m="$TMP/mutant.sh" hits
  sed "$2" "$GRILL" > "$m"
  if ! cmp -s "$GRILL" "$m"; then
    hits="$(grep -cE "$DENY_RE" <<< "$(emitted_corpus "$m")")"
    if [[ "$3" == "catch" ]]; then
      check "oracle $1" "$([[ "$hits" -gt 0 ]] && echo 0 || echo 1)"
    else
      check "oracle $1" "$([[ "$hits" -eq 0 ]] && echo 0 || echo 1)"
    fi
  else
    check "oracle $1 (mutation was a no-op — the anchor moved)" 1
  fi
}
mutate "mutant: a banned token at a direct call-site literal is caught" \
  's|so this one cannot be anything else|so this one cannot be anything else in Stage 5|' catch
mutate "mutant: a banned token at an indirect (ev=) literal is caught" \
  's|matches 0 of the repo|matches 0 of the stages/6 repo|' catch

# Control 4 — COMMENT IMMUNITY, which is what makes this a call-site scan rather than a
# whole-file grep: comments may describe retired mechanisms, emitted strings may not.
mutate "mutant: a banned token injected into a COMMENT is NOT caught" \
  's|^# Read-only, no network, bash-3.2 safe.|# Read-only, no network. Stage 5 visualCapture screenshot.|' clean

if [[ "$FAILS" -gt 0 ]]; then echo "config-grill selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "config-grill selftest: all green"
