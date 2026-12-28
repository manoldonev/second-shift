#!/usr/bin/env bash
# doctor-selftest.sh — hermetic selftest for doctor.sh (no claude binary, no network).
# All data sources are env-injected files; the install tree is a fake cache under mktemp.
set -euo pipefail
# Hermetic: a caller's value would clobber the fixtures.
unset SECOND_SHIFT_TIER_DOC CLAUDE_CONFIG_DIR RUN_WORKTREE_ROOT
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCTOR="$HERE/doctor.sh"; FIX="$HERE/doctor-fixtures"; FAILS=0
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }

scenario() { # $1 label, $2 plugin-list fixture, $3 settings fixture, $4 marketplace fixture,
             # $5 expected exit code, $6 expected substring in output,
             # $7 (optional) lock fixture — default lock-v1.json
             # $8 (optional) config fixture — default config-valid.json
             # $9 (optional) SECOND_SHIFT_CONFIG_GRILL override. Empty is indistinguishable
             #    from unset — doctor reads it as `${SECOND_SHIFT_CONFIG_GRILL:-…}` — so every
             #    pre-existing call site keeps resolving the real checker unchanged.
             # USER_FIXTURE (env): the DOCTOR_USER_SETTINGS value; empty = doctor's own path.
  local root="$TMP/$1"; mkdir -p "$root/.claude"
  cp "$FIX/${7:-lock-v1.json}" "$root/.claude/second-shift.lock.json"
  cp "$FIX/${8:-config-valid.json}" "$root/.claude/second-shift.config.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/$3" > "$root/.claude/settings.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/$2" > "$TMP/$1-pluglist.json"
  local out rc=0
  out="$(DOCTOR_REPO_ROOT="$root" DOCTOR_PLUGIN_LIST_FILE="$TMP/$1-pluglist.json" \
         DOCTOR_MARKETPLACE_LIST_FILE="$FIX/$4" DOCTOR_USER_SETTINGS="${USER_FIXTURE-$TMP/empty-user-settings.json}" \
         SECOND_SHIFT_CONFIG_GRILL="${9:-}" \
         bash "$DOCTOR" 2>&1)" || rc=$?
  LAST_OUT="$out"
  if [[ "$rc" -eq "$5" ]] && grep -qF "$6" <<< "$out"; then check "$1" 0
  else check "$1 (rc=$rc want $5; grep '$6' failed)" 1; echo "$out" | sed 's/^/      /' | head -12; fi
}
# Further checks on the output of the last scenario: $1 label, $2 substring.
says()  { if grep -qF -- "$2" <<< "$LAST_OUT"; then check "$1" 0; else check "$1 (no '$2')" 1; awk '{print "      " $0}' <<< "$LAST_OUT"; fi; }
quiet() { if grep -qF -- "$2" <<< "$LAST_OUT"; then check "$1 (found '$2')" 1; else check "$1" 0; fi; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home" "$TMP/scratch" "$TMP/run"
export HOME="$TMP/home" TMPDIR="$TMP/run" CLAUDE_CODE_TMPDIR="$TMP/scratch" PATH="$TMP/bin:$PATH"
echo '{}' > "$TMP/empty-user-settings.json"
# Hermetic: doctor's gh read (what is the newest release?) goes to a fake. The default fake is
# offline; the scenarios that need an answer swap in one that has it.
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP/gh-offline"; chmod +x "$TMP/gh-offline"
export DOCTOR_GH="$TMP/gh-offline"
# The disk part reads fixtures only. This du gives each folder the sum of the .size files in it, in the
# two forms that doctor calls. This docker lists the volumes in $VOLUMES. Without the file it gives the
# recorded answer of the real client with no daemon:
# DOCKER_HOST=unix:///nonexistent.sock docker volume ls -qf dangling=true
export VOLUMES="$TMP/no-volumes" DOCKER_LOG="$TMP/docker.log"
cat > "$TMP/bin/du" <<'EOF'
#!/usr/bin/env bash
row() { printf '%s\t%s\n' "$(find "$1" -name .size -exec cat {} + | awk '{ kb += $1 } END { printf "%d", kb }')" "$1"; }
if [[ "$1" == -sk ]]; then
  shift; [[ "$1" != -- ]] || shift
  for p in "$@"; do row "$p"; done
else
  find "$4" -depth -mindepth 1 -maxdepth "$3" -type d | while IFS= read -r p; do row "$p"; done
  row "$4"
fi
EOF
cat > "$TMP/bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$DOCKER_LOG"
[[ -f "$VOLUMES" ]] || { echo "failed to connect to the docker API at unix:///nonexistent.sock; check if the path is correct and if the daemon is running: dial unix /nonexistent.sock: connect: no such file or directory" >&2; exit 1; }
cat "$VOLUMES"
EOF
chmod +x "$TMP/bin/du" "$TMP/bin/docker"
# Fake install tree mirroring the cache layout. Skill dir names are REAL plugin skill names —
# the shadow scan compares against these basenames.
INSTALL="$TMP/cache"
mkdir -p "$INSTALL/dev-pipeline/2.1.0/skills/run" "$INSTALL/dev-pipeline/2.1.0/tools" \
         "$INSTALL/review-toolkit/2.0.2/skills/review-lead" \
         "$INSTALL/intake-toolkit/2.0.0/skills/intake" \
         "$INSTALL/second-shift/1.0.0/skills/onboard" \
         "$INSTALL/second-shift/1.0.0/skills/doctor"
# The stub echoes the tier doc it was handed, so a scenario can see what doctor passed.
# shellcheck disable=SC2016 # emitting a literal stub script — $1 must not expand here
printf '#!/usr/bin/env bash\necho "config-lint: OK ($1) tier-doc=${SECOND_SHIFT_TIER_DOC:-unset}"\n' > "$INSTALL/dev-pipeline/2.1.0/tools/config-lint.sh"
# An older dev-pipeline install still carries claims-lint.sh. Doctor no longer runs it, so a copy
# that fails must not move any scenario's exit code (every green scenario below reds if it does).
printf '#!/usr/bin/env bash\necho "claims-lint: expired claim"; exit 1\n' > "$INSTALL/dev-pipeline/2.1.0/tools/claims-lint.sh"

echo "doctor selftest:"
scenario green            plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "summary: 0 failed"
# config-lint reads the tier alphabet from the review-toolkit that is ENABLED, not whichever
# cached copy its own resolver would find.
says tier-doc "tier-doc=$INSTALL/review-toolkit/2.0.2/model-tiering.md"
says pinned-warn "WARN  this repo is pinned to v9.9.0"
# A committed plugin list creates project-scope records.
says listed-warn "enables dev-pipeline@second-shift, review-toolkit@second-shift"
# The clean counterpart of grill-finding, so that WARN is not a constant.
says grill-clean "config grill: no findings"
# second-shift installs at user scope, so a plugin the settings still list gets a user-scope
# remedy too.
scenario missing-plugin   plugin-list-missing.json settings-green.json     marketplace-list-pinned.json  1 "claude plugin install dev-pipeline@second-shift --scope user"
if grep -qF "dev-pipeline@second-shift --scope project" <<< "$LAST_OUT"; then check "missing-plugin prints no project-scope remedy" 1
else check "missing-plugin prints no project-scope remedy" 0; fi
scenario missing-unlisted plugin-list-missing.json settings-unlisted.json  marketplace-list-pinned.json  1 "claude plugin install dev-pipeline@second-shift --scope user"
if grep -qF "dev-pipeline@second-shift --scope project" <<< "$LAST_OUT"; then check "missing-unlisted prints no project-scope remedy" 1
else check "missing-unlisted prints no project-scope remedy" 0; fi
# An exact version in the lockfile is not compared with the install.
scenario pinned-behind    plugin-list-behind.json  settings-green.json     marketplace-list-pinned.json  0 "OK    dev-pipeline @ 2.0.1 installed"
# A following repo's missing registration names its ref and turns auto-update on.
scenario follow-mkt-missing plugin-list-behind.json settings-follow-stable.json marketplace-list-empty.json 0 "Fix: claude plugin marketplace add manoldonev/second-shift@stable, then turn on its auto-update" lock-follow-stable.json
scenario ref-drift        plugin-list-green.json   settings-ref-drift.json marketplace-list-pinned.json  1 "settings ref (v9.8.0) and lockfile ref (v9.9.0) disagree"
scenario refless-shadow   plugin-list-green.json   settings-green.json     marketplace-list-refless.json 0 "ref-less"
# A following install: auto-update on, no ref in settings or lockfile, versions "latest". A ref-less
# registration then matches the project instead of shadowing it. Without auto-update the same
# ref-less settings are still an unpinned install and FAIL.
scenario follow-default   plugin-list-behind.json  settings-follow-default.json marketplace-list-refless.json 0 "follow the marketplace's default branch, with auto-update" lock-follow-default.json
if grep -qF "shadows the project pin" <<< "$LAST_OUT"; then check "follow-default does not warn about a ref-less shadow" 1
else check "follow-default does not warn about a ref-less shadow" 0; fi
scenario refless-no-auto  plugin-list-green.json   settings-refless.json   marketplace-list-refless.json 1 "shadows the project pin" lock-follow-default.json
if grep -qF "follows the default branch, as the project does" <<< "$LAST_OUT"; then check "refless-no-auto does not call the registration aligned" 1
else check "refless-no-auto does not call the registration aligned" 0; fi
if grep -qF 'restore it to follow the default branch' <<< "$LAST_OUT" && ! grep -qF 'add \"ref\": \"\"' <<< "$LAST_OUT" && ! grep -qF '"ref": ""' <<< "$LAST_OUT"; then check "refless-no-auto names autoUpdate, never an empty ref" 0
else check "refless-no-auto names autoUpdate, never an empty ref" 1; fi
# The text fallback (no --json) judges a following repo the same way.
scenario follow-default-text plugin-list-behind.json settings-follow-default.json marketplace-list-refless.txt 0 "registration follows the default branch, as the project does" lock-follow-default.json
# A following repo needs this machine's registration on the ref it follows: frozen on a tag,
# or ref-less while the repo follows stable, its plugins never update.
scenario follow-frozen-reg plugin-list-behind.json settings-follow-stable.json marketplace-list-pinned.json 1 "registration is on v9.9.0, but the repo follows stable" lock-follow-stable.json
says follow-frozen-fix "Fix: claude plugin marketplace add manoldonev/second-shift@stable (in-place replace"
# A registration on another moving ref still updates (the maintainer's main), so it is a WARN.
scenario follow-refless-reg plugin-list-behind.json settings-follow-stable.json marketplace-list-refless.json 0 "registration follows the default branch, not stable" lock-follow-stable.json
scenario follow-default-tagged-reg plugin-list-behind.json settings-follow-default.json marketplace-list-pinned.json 1 "registration is on v9.9.0, but the repo follows the default branch" lock-follow-default.json
scenario follow-frozen-text plugin-list-behind.json settings-follow-stable.json marketplace-list-pinned.txt 1 "registration is on v9.9.0, but the repo follows stable" lock-follow-stable.json
scenario pinned-reg-text  plugin-list-green.json   settings-green.json     marketplace-list-pinned.txt  0 "marketplace registration carries a ref (v9.9.0)"
# Auto-update on a release tag changes nothing: the tag never moves, so it is still a pin.
scenario tag-auto-warn    plugin-list-green.json   settings-tag-auto.json  marketplace-list-pinned.json  0 "WARN  this repo is pinned to v9.9.0"
# WARN-only scenarios (exit stays 0): shadow skill + opt-out.
# Extra files are pre-created under $TMP/<label> BEFORE the scenario call
# (scenario's mkdir -p tolerates the existing tree). The shadow uses the REAL
# colliding name: dev-pipeline ships skills/run.
mkdir -p "$TMP/shadow-skill/.claude/skills/run"
scenario shadow-skill     plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "shadows plugin-shipped"
# An opt-out warns and exits 0 for every plugin, also for a toolkit that dev-pipeline needs.
mkdir -p "$TMP/opt-out/.claude"; cp "$FIX/settings-optout.local.json" "$TMP/opt-out/.claude/settings.local.json"
scenario opt-out          plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "intake-toolkit disabled in settings.local.json — you're opting out"
if grep -qF 'dev-pipeline needs intake-toolkit turned on. Fix: delete the "intake-toolkit@second-shift": false entry from that file, or turn dev-pipeline off too' <<< "$LAST_OUT" \
   && ! grep -qF "That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of intake-toolkit names dev-pipeline and the fix" 0
else check "opt-out of intake-toolkit names dev-pipeline and the fix" 1; fi
mkdir -p "$TMP/opt-out-review/.claude"
echo '{"enabledPlugins": {"review-toolkit@second-shift": false}}' > "$TMP/opt-out-review/.claude/settings.local.json"
scenario opt-out-review   plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 'dev-pipeline and intake-toolkit need review-toolkit turned on. Fix: delete the "review-toolkit@second-shift": false entry from that file, or turn dev-pipeline and intake-toolkit off too'
if grep -qF "That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of review-toolkit is not called sanctioned" 1
else check "opt-out of review-toolkit is not called sanctioned" 0; fi
# ...and the SAME flip in the COMMITTED settings.json — the file onboard writes and therefore
# where a hand edit actually lands; a scan of the local/user pair alone says nothing here.
scenario opt-out-committed plugin-list-green.json  settings-optout-committed.json marketplace-list-pinned.json 0 "intake-toolkit disabled in settings.json — you're opting out"
# An opted-out plugin need not be installed: the review-only downgrade installs one plugin.
scenario opt-out-missing  plugin-list-missing.json settings-optout-dev.json marketplace-list-pinned.json 0 "dev-pipeline: not installed, and turned off for this repo"
if grep -qF "dev-pipeline disabled in settings.json — you're opting out of its capabilities (see .claude/SECOND-SHIFT.md). That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of a plugin that no other one needs stays sanctioned" 0
else check "opt-out of a plugin that no other one needs stays sanctioned" 1; fi
# --- config grill ---------------------------------------------------------------------------
# A grill finding is ADVISORY: it prints as a WARN with its proposal and must NOT move the exit
# code — the config has no key to declare a deliberate opt-out in, so a FAIL would hold a repo
# non-zero forever. Vehicle: a tracked pom.xml that no configured check builds.
git init -q "$TMP/grill-finding"; : > "$TMP/grill-finding/pom.xml"; git -C "$TMP/grill-finding" add pom.xml
scenario grill-finding    plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "WARN  config grill [T7.jvm-build.grill-finding]" lock-v1.json config-grill-finding.json
# A notEvaluated entry is NOT a finding: no proposal. It renders as a note.
says grill-noteval "note  config grill not evaluated [commands.other]"
# The two DEGRADE branches. Neither can produce a wrong verdict — both are `warn`, so neither
# moves the exit code — and that is exactly why they need pinning: a broken integration reads
# as green, and the scenarios above all run the real checker successfully, so nothing else here
# would notice if either branch stopped saying anything at all.
printf '#!/usr/bin/env bash\nexit 9\n' > "$TMP/grill-broken.sh"
scenario grill-degraded-rc      plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "config grill could not run against" lock-v1.json config-valid.json "$TMP/grill-broken.sh"
scenario grill-degraded-missing plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "config-grill.sh not found next to doctor" lock-v1.json config-valid.json "$TMP/no-such-grill.sh"

# --- Java for a configured Maven or Gradle call ----------------------------------------------
# java-none has the output and exit code of macOS's /usr/bin/java on a machine with no JDK.
mkdir -p "$TMP/java-none" "$TMP/jdk/bin" "$TMP/fix-java"
printf '#!/bin/sh\necho "Unable to locate a Java Runtime." >&2\nexit 1\n' > "$TMP/java-none/java"
printf '#!/bin/sh\necho "openjdk version \\"21.0.2\\"" >&2\n' > "$TMP/jdk/bin/java"
chmod +x "$TMP/java-none/java" "$TMP/jdk/bin/java"
cp "$FIX"/* "$TMP/fix-java/"
# java_scenario <label> <java dir on the PATH> <JAVA_HOME> <commands as JSON> <expected substring>
java_scenario() {
  jq --argjson c "$4" '.commands = $c' "$FIX/config-valid.json" > "$TMP/fix-java/$1.json"
  JAVA_HOME="$3" PATH="$2:$PATH" FIX="$TMP/fix-java" \
    scenario "$1" plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "$5" lock-v1.json "$1.json"
}
no_java_line() { if grep -qF "Java" <<< "$LAST_OUT"; then check "$1" 1; else check "$1" 0; fi; }
NPM='{"app":{"lint":"npm run lint","test":"npm run test","lanes":[{"name":"i","commands":["npm ci"]}]}}'
GRADLE='{"app":{"lint":"npm run lint","typecheck":"./gradlew compileJava","test":"./gradlew test"}}'
java_scenario java-missing "$TMP/java-none" "" "$GRADLE" \
  "WARN  config: commands.app.typecheck (\"./gradlew compileJava\") calls Maven or Gradle, and no Java runtime was found: there is no JAVA_HOME, and \`java -version\` fails"
if [[ "$(grep -c "Java runtime" <<< "$LAST_OUT")" -eq 1 ]]; then check "two Gradle commands give one Java WARN" 0
else check "two Gradle commands give one Java WARN" 1; fi
java_scenario java-present "$TMP/jdk/bin" "" "$GRADLE" "summary: 0 failed"
no_java_line "a Java that runs adds no Java line"
java_scenario java-npm-only "$TMP/java-none" "" "$NPM" "summary: 0 failed"
no_java_line "only npm commands add no Java line"
# JAVA_HOME decides alone, in both directions, as it does for the wrappers.
java_scenario java-home-bad "$TMP/jdk/bin" "$TMP/no-jdk" "$GRADLE" "JAVA_HOME is $TMP/no-jdk, and $TMP/no-jdk/bin/java -version fails"
java_scenario java-home-good "$TMP/java-none" "$TMP/jdk" "$GRADLE" "summary: 0 failed"
no_java_line "a JAVA_HOME that runs adds no Java line"
java_scenario java-lanes "$TMP/java-none" "" '{"app":{"lint":null,"lanes":[{"name":"i","commands":["npm ci","mvn -B install"]}]}}' \
  'commands.app.lanes ("mvn -B install")'
java_scenario java-extra-lanes "$TMP/java-none" "" '{"app":{"extraLanes":[{"name":"b","commands":["(cd api && gradle build)"]}]}}' \
  'commands.app.extraLanes ("(cd api && gradle build)")'
java_scenario java-quoted "$TMP/java-none" "" '{"app":{"test":"npm run test"},"api":{"test":"\"my api/mvnw\" test"}}' \
  'commands.api.test (""my api/mvnw" test")'
# The check does not see a command's own Java, so the warning says when to ignore it.
java_scenario java-inline "$TMP/java-none" "" '{"app":{"typecheck":"JAVA_HOME=/opt/jdk ./gradlew compileJava"}}' \
  "Ignore this when the command finds its own Java, for example by an inline JAVA_HOME"

# render_scenario <label> <liveRender as JSON> <expected substring>: only npm commands, and no Java.
render_scenario() {
  jq --argjson c "$NPM" --argjson r "$2" '.commands = $c | .design.liveRender = $r' "$FIX/config-valid.json" > "$TMP/fix-java/$1.json"
  JAVA_HOME="" PATH="$TMP/java-none:$PATH" FIX="$TMP/fix-java" \
    scenario "$1" plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "$3" lock-v1.json "$1.json"
}
render_scenario java-render '{"command":"npm run render","smokeCommand":"./mvnw verify"}' 'design.liveRender.smokeCommand ("./mvnw verify")'

# A config that is not JSON is named as such, not left to degrade into silent 7.x reads.
scenario config-malformed plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 "is not valid JSON" lock-v1.json config-malformed.txt

# --- the headings of qa-context.md -----------------------------------------------------------
mkdir -p "$TMP/qa-headings/.claude/second-shift"
cat > "$TMP/qa-headings/.claude/second-shift/qa-context.md" <<'EOF'
# QA context — app

## Sources
## Targets
### Local
## Domain coverage
## Run channels
## Read-back
```markdown
## Quoted
```
## Test data
## Test Data
EOF
scenario qa-headings      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 'WARN  "## Test Data" in .claude/second-shift/qa-context.md'
check "one wrong heading gives one warning" "$(grep -qx 1 <<< "$(grep -cF 'qa-context.md' <<< "$LAST_OUT")"; echo $?)"
# Onboard runs doctor on qa-context.md in a repo that has no lockfile yet.
mkdir -p "$TMP/qa-no-lock/.claude/second-shift"
cp "$TMP/qa-headings/.claude/second-shift/qa-context.md" "$TMP/qa-no-lock/.claude/second-shift/"
scenario qa-no-lock       plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 'WARN  "## Test Data" in .claude/second-shift/qa-context.md' config-malformed.txt
says qa-no-lock-fail "FAIL  no valid $TMP/qa-no-lock/.claude/second-shift.lock.json"

# --- an agent file for each added reviewer ---------------------------------------------------
mkdir -p "$TMP/added-reviewers/.claude/agents"
: > "$TMP/added-reviewers/.claude/agents/orders-reviewer.md"
scenario added-reviewers  plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 \
  'FAIL  config: reviewers.add names "billing-reviewer", and .claude/agents/billing-reviewer.md does not exist' lock-v1.json config-reviewers-add.json
quiet "an added reviewer with a file gives no line" "orders-reviewer"

# --- the newest release, in a repo that follows a moving ref -----------------------------------
UNREAD="note  the newest release could not be read, so no installed version is compared with it — check gh auth status and the network"
follows() { scenario "$1" plugin-list-behind.json settings-follow-stable.json marketplace-list-stable.json 0 "$2" lock-follow-stable.json; }

follows follow-stable "marketplace registration follows stable, as the project does"
quiet "follow-stable adds no pin WARN" "is pinned to"
says  unlisted-quiet "settings ref == lockfile ref (stable)"
quiet "settings that list no plugin add no listed WARN" "steers installs to project scope"
says  newest-offline "$UNREAD"
says  "a failed lookup keeps the OK lines" "OK    dev-pipeline @ 2.0.1 installed"

mkdir "$TMP/config-dir"
echo '{"enabledPlugins":{"intake-toolkit@second-shift":false}}' > "$TMP/config-dir/settings.json"
USER_FIXTURE="" CLAUDE_CONFIG_DIR="$TMP/config-dir" \
  scenario user-settings-config-dir plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "intake-toolkit disabled in settings.json — you're opting out"

# The fake serves v9.10.0, where dev-pipeline and second-shift are newer than the behind fixture's
# installs, intake-toolkit is older and the rest are equal. It logs each call. A plugin named in
# $GH_UNREADABLE fails with exit 1, gh's documented code for a failed command
# (https://cli.github.com/manual/gh_help_exit-codes).
cat > "$TMP/gh-newer" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
case "$2" in
  repos/manoldonev/second-shift/releases/latest) echo "v9.10.0" ;;
  repos/manoldonev/second-shift/contents/plugins/*/.claude-plugin/plugin.json\?ref=v9.10.0)
    p="${2#*/contents/plugins/}"; p="${p%%/*}"
    [ "$p" = "${GH_UNREADABLE:-}" ] && exit 1
    case "$p" in
      dev-pipeline) v=2.1.0 ;; review-toolkit) v=2.0.2 ;; intake-toolkit) v=1.9.0 ;;
      second-shift) v=1.1.0 ;; *) exit 1 ;;
    esac
    printf '{ "version": "%s" }' "$v" | base64 | fold -w 20 ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$TMP/gh-newer"
export GH_LOG="$TMP/gh.log"
COMES_BACK="then /reload-plugins. If this WARN comes back, auto-update does not reach this machine"
no_lookup() { if grep -qF releases/latest "$GH_LOG" 2>/dev/null; then check "$1" 1; else check "$1" 0; fi; }

DOCTOR_GH="$TMP/gh-newer" follows newest-project "WARN  dev-pipeline: installed 2.0.1 is older than 2.1.0, its version at the newest release (v9.10.0). Fix: claude plugin marketplace update second-shift && claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user, $COMES_BACK"
says  "a user record is updated in place" "WARN  second-shift: installed 1.0.0 is older than 1.1.0, its version at the newest release (v9.10.0). Fix: claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift, $COMES_BACK"
says  "an equal install keeps its OK line" "OK    review-toolkit @ 2.0.2 installed"
says  "a newer install keeps its OK line" "OK    intake-toolkit @ 2.0.0 installed"
quiet "an older install gets no OK line" "OK    dev-pipeline @"
quiet "the older-install WARN sets no restart note" "RESTART the session"
# A project record beside a user record. The user record in the fixture is the one updated last and
# is current; the project record is the one that loads, so it is the one that is judged.
DOCTOR_GH="$TMP/gh-newer" scenario shadowed-verdict plugin-list-shadowed.json settings-follow-stable.json marketplace-list-stable.json 0 \
  "WARN  dev-pipeline: installed 2.0.1 is older than 2.1.0, its version at the newest release (v9.10.0). Fix: claude plugin marketplace update second-shift && claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user" lock-follow-stable.json
# A repo moved to stable by hand can keep exact versions in its lockfile. The ref decides, not they.
DOCTOR_GH="$TMP/gh-newer" scenario newest-exact-lock plugin-list-behind.json settings-follow-stable.json marketplace-list-stable.json 0 \
  "WARN  dev-pipeline: installed 2.0.1 is older than 2.1.0" lock-stable-exact.json
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-tag plugin-list-behind.json settings-stable-no-auto.json marketplace-list-pinned.json 0 \
  "Fix: claude plugin marketplace add manoldonev/second-shift@stable && claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift" lock-follow-stable.json
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-none plugin-list-behind.json settings-follow-stable.json marketplace-list-empty.json 0 \
  "Fix: claude plugin marketplace add manoldonev/second-shift@stable && claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift" lock-follow-stable.json
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-main plugin-list-behind.json settings-follow-stable.json marketplace-list-main.json 0 "registration follows main, not stable" lock-follow-stable.json
says "a registration on main still gets the older-install WARN" "second-shift: installed 1.0.0 is older than 1.1.0"

DOCTOR_GH="$TMP/gh-newer" GH_UNREADABLE=intake-toolkit follows newest-one-unreadable "$UNREAD"
quiet "one unreadable plugin compares no version" "is older than"
if [[ "$(grep -cF "could not be read, so no installed" <<< "$LAST_OUT")" -eq 1 ]]; then check "a failed lookup is one note" 0
else check "a failed lookup is one note" 1; fi

: > "$GH_LOG"
# The "latest" lockfile is presence-only: the drifted install (behind fixture) still exits 0.
DOCTOR_GH="$TMP/gh-newer" scenario pinned-no-lines plugin-list-behind.json settings-green.json marketplace-list-pinned.json 0 "OK    dev-pipeline @ 2.0.1 installed" lock-latest.json
quiet "a pinned repo gets no older-install WARN" "is older than"
DOCTOR_GH="$TMP/gh-newer" scenario main-no-lines plugin-list-behind.json settings-main-no-auto.json marketplace-list-main.json 0 "OK    dev-pipeline @ 2.0.1 installed" lock-main.json
quiet "a repo on main gets no older-install WARN" "is older than"
DOCTOR_GH="$TMP/gh-newer" scenario refless-no-lines plugin-list-behind.json settings-refless.json marketplace-list-refless.json 1 "settings and lockfile carry no ref" lock-follow-default.json
no_lookup "none of the three looks up the newest release"

# --- a lockfile that names audit-toolkit ---------------------------------------------------------
AFIX="$TMP/audit-fixtures"; cp -R "$FIX" "$AFIX"
jq '.plugins["audit-toolkit"] = "8.0.0"' "$FIX/lock-v1.json" > "$AFIX/lock-audit.json"
FIX="$AFIX" scenario audit-missing plugin-list-green.json settings-green.json marketplace-list-pinned.json 1 \
  "FAIL  audit-toolkit: in the lockfile but neither installed nor enabled here. Fix: claude plugin install audit-toolkit@second-shift --scope user" lock-audit.json
quiet "a missing audit-toolkit is not called retired" "is retired"

# --- disk ------------------------------------------------------------------------------------------
disk() { scenario "$1" plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "$2"; }
sized() { mkdir -p "$1"; echo "$2" > "$1/.size"; }
volumes() { local i; for ((i = 0; i < $1; i++)); do printf '%064x\n' "$i"; done; echo my-data; }

disk disk-none "OK    old cache ~/.cache/second-shift: absent"
says "no scratch area is a note" "note  scratch folders: no scratch folder"
says "no docker is a note" "note  docker volumes: docker is not installed or not running"
quiet "outside a git repo there is no line on other worktrees" "other worktrees"
scenario disk-no-lock plugin-list-green.json settings-green.json marketplace-list-pinned.json 1 "docker volumes:" config-malformed.txt

GB=1048576
PAD="$TMP/scratch/claude-$(id -u)/s/one/scratchpad"
REAL="$(cd -P "$TMP" && pwd -P)"
repo() { git init -q "$1"; git -C "$1" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m init; }
tree() { git -C "$1" worktree add -q --detach "$2"; sized "$2" "$3"; }
sized "$PAD/a" $((3 * GB)); sized "$PAD/b" $((5 * GB))
# Neither is directly inside a scratchpad. Both count, and neither is listed.
sized "${PAD%/*}/tasks/x" "$GB"; sized "$PAD/a/deep" "$GB"
sized "$HOME/.cache/second-shift" $((10 * GB))
repo "$TMP/disk-low"; tree "$TMP/disk-low" "$TMP/disk-low-worktrees/1" $((10 * GB))
# The inner worktree is inside the outer one, so its size counts once.
tree "$TMP/disk-low" "$TMP/outer" $((6 * GB)); tree "$TMP/disk-low" "$TMP/outer/inner" $((4 * GB))
volumes 100 > "$TMP/volumes-100"; volumes 101 > "$TMP/volumes-101"
VOLUMES="$TMP/volumes-100" disk disk-low "OK    scratch folders: 10.0 GB"
says "a folder inside a scratchpad is listed with all that it holds" "4.0 GB  $(cd -P "$PAD" && pwd -P)/a"
quiet "a folder beside a scratchpad is not listed" "tasks/x"
quiet "a folder deeper in a scratchpad is not listed" "/a/deep"
says "the other worktrees at their limit" "OK    other worktrees of this repo: 10.0 GB"
says "an other worktree is listed" "10.0 GB  $REAL/outer"
says "the cache at its limit" "OK    old cache ~/.cache/second-shift: 10.0 GB"
says "the worktrees at their limit" "OK    pipeline worktrees in $(cd -P "$TMP" && pwd -P)/disk-low-worktrees: 10.0 GB"
says "a named volume is not counted" "OK    docker volumes: 100 nameless volumes"
SUMMARY_AT="$(grep -n 'summary: ' <<<"$LAST_OUT" | cut -d: -f1)"; DISK_AT="$(grep -n 'note  disk: ' <<<"$LAST_OUT" | cut -d: -f1)"
check "the disk part comes right after the summary" "$((DISK_AT - SUMMARY_AT - 1))"
check "the volumes are the last line" "$(tail -n 1 <<<"$LAST_OUT" | grep -q 'docker volumes: '; echo $?)"

mkdir "$TMP/linked"; ln -s "$TMP/scratch/claude-$(id -u)" "$TMP/linked/claude-$(id -u)"
CLAUDE_CODE_TMPDIR="$TMP/linked" disk disk-linked "note  scratch folders: no scratch folder"

AREA="claude-$(id -u)"
sized "$TMP/new-layout/$AREA/s/one/two/three/four/five" $((10 * GB + 1))
repo "$TMP/disk-new-layout"
CLAUDE_CODE_TMPDIR="$TMP/new-layout" disk disk-new-layout "WARN  scratch folders in $REAL/new-layout/$AREA: 10.0 GB"
quiet "a full area in an unknown layout gets no OK line" "OK    scratch folders"
quiet "an unknown layout has no folder to list" "$AREA/s"
says "a repo with no other worktree" "OK    other worktrees of this repo: none"

# A loose file in the scratchpad puts the area above the limit.
echo 1 > "$PAD/.size"
sized "$HOME/.cache/second-shift" $((10 * GB + 1))
repo "$TMP/disk-high"
tree "$TMP/disk-high" "$TMP/wts/7" $((10 * GB)); sized "$TMP/wts/8" 1
tree "$TMP/disk-high" "$TMP/my trees/big" $((10 * GB)); tree "$TMP/disk-high" "$TMP/disk-high/.claude/worktrees/agent" 1
tree "$TMP/disk-high" "$TMP/gone" "$GB"; rm -rf "$TMP/gone"
disk_tree() { find "$TMP/scratch" "$HOME/.cache" "$TMP/wts" "$TMP/my trees" "$TMP/disk-high/.claude/worktrees" | sort; git -C "$TMP/disk-high" worktree list; }
TREE="$(disk_tree)"
: > "$DOCKER_LOG"
RUN_WORKTREE_ROOT="$TMP/wts" VOLUMES="$TMP/volumes-101" disk disk-high "WARN  scratch folders in $REAL/scratch/$AREA: 10.0 GB"
SCRATCH_WARN="$(grep 'WARN  scratch folders' <<<"$LAST_OUT" || true)"
check "the scratch warning names no script and no rm" "$(grep -qE '\.sh|(^|[^[:alnum:]])rm([^[:alnum:]]|$)' <<<"$SCRATCH_WARN" && echo 1 || echo 0)"
says "the largest scratch folder is named" "5.0 GB  $(cd -P "$PAD" && pwd -P)/b"
says "the other worktrees above their limit" "WARN  other worktrees of this repo: 10.0 GB"
says "the command that frees an other worktree" "10.0 GB  git worktree remove $(printf '%q' "$REAL/my trees/big")"
says "a worktree of Claude Code is an other worktree" "git worktree remove $REAL/disk-high/.claude/worktrees/agent"
OTHERS="$(sed -n '/other worktrees of this repo/,/docker volumes/p' <<<"$LAST_OUT")"
check "the main checkout, a pipeline worktree and a gone one are not listed" "$(($(grep -c 'git worktree remove' <<<"$OTHERS") - 2))"
says "the cache above its limit" "WARN  old cache ~/.cache/second-shift: 10.0 GB, and nothing uses it now. Move out first any result file that has no other copy. Fix: rm -rf ~/.cache/second-shift"
says "the worktrees above their limit" "WARN  pipeline worktrees in $(cd -P "$TMP/wts" && pwd -P): 10.0 GB"
says "the command that frees a worktree" "git worktree remove $(cd -P "$TMP/wts" && pwd -P)/7"
says "the volumes above their limit" "WARN  docker volumes: 101 nameless volumes"
quiet "no command that can remove a named volume" "volume prune"
check "doctor only lists volumes" "$(grep -vqx 'volume ls -qf dangling=true' "$DOCKER_LOG" && echo 1 || echo 0)"
if [[ "$TREE" == "$(disk_tree)" ]]; then check "doctor deletes nothing" 0; else check "doctor deletes nothing" 1; fi
# The printed filter, on the same list, keeps the nameless volumes only.
FILTER="$(sed -n "s/.*| grep -E '\([^']*\)' |.*/\1/p" <<<"$LAST_OUT")"
check "the printed command leaves out the named volume" "$(($(grep -cE "$FILTER" "$TMP/volumes-101") - 101))"

if [[ "$FAILS" -gt 0 ]]; then echo "doctor selftest: $FAILS FAILURE(S)"; exit 1; fi

echo "doctor selftest: all green"
