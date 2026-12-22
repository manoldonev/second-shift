#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the plans' backticks are their text
# run-junit-selftest.sh — run.sh scenario slice: the fails-without-the-change check judges each named JUnit test of a
# junit-xml runner by its rows in the XML reports, running the runner's classes in one Maven or Gradle call per leg.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
#
# Maven is a fake (tools/fake-mvn.sh in the fixture repo): CI has no Maven repository to resolve from. Its shapes come from the
# sources of maven-surefire 3.7.0 and maven-compiler-plugin:
#   - the XML: StatelessXmlReporter.java (testcase name/classname, a failure, error or skipped child, flakyFailure with a
#     stackTrace child, system-out as CDATA); an @Nested row has classname Outer$Inner (Surefire2117XmlReportingNestedIT.java)
#   - a parameterized row's name, m(int)[1] and m[0]: surefire-junit-platform's RunListenerAdapter.java
#   - a compile failure: `[ERROR] <absolute path>:[<line>,<column>] <message>`, no report, and the modules after it are not
#     run (Maven's default --fail-fast, which maven.test.failure.ignore does not change)
# No real Maven run has confirmed them.
#
# Gradle is the same script under the name tools/fake-gradle.sh. Its shapes come from the Gradle 9.9.4 sources:
#   - the XML: JUnitXmlResultWriter.java writes the display name as the row's name, and escapes < > & and "
#   - a module with no matching class fails with "No tests found for given includes" (AbstractTestTask.java)
#   - a compile failure: `<absolute path>:<line>: error: <message>` (DiagnosticToProblemListener.java); with --continue the
#     modules that do not depend on the broken one still run
# No real Gradle run has confirmed them.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-junit-selftest] the per-test judge of the junit-xml runners, one Maven or Gradle call per runner per leg"

# A test class is lines the fake reads, tab-separated: `<kind> <nested classes joined by $, or -> <row name> <shell condition>`.
# T fails and E errors when the condition does not hold; SKIP, FLAKY (it passed on a rerun) and ECHO (it passes, and prints
# text shaped like rows) take no condition. `COMPILE <condition> <line>` in any .java test source of a module: when the
# condition does not hold, the module's test code does not compile and Maven prints the line (@WT@ is the worktree).
# HANG and OK in a COMPILE line's third field make that call hang or exit 0
fake_tool() { # fake_tool <calls log> -> the script on stdout; the name it is called by says which tool it is
  printf '#!/usr/bin/env bash\nCALLS=%q\n' "$1"
  cat <<'EOF'
classes=""; pl=""; ignore=0; prev=""; dir=.; reports=target/surefire-reports
gradle=0; case "$0" in *gradle*) gradle=1; reports=build/test-results/test ;; esac
for a in "$@"; do
  case "$a" in -Dtest=*) classes="${a#-Dtest=}" ;; -Dmaven.test.failure.ignore=true) ignore=1 ;; esac
  case "$prev" in -pl) pl="$a" ;; -p) dir="$a" ;; --tests) classes="$classes $a" ;; esac
  prev="$a"
done
if [ "$gradle" -eq 1 ]; then echo "call $(cat src/a.ts) $*" >> "$CALLS"; else echo "call $(cat src/a.ts) ${pl:-all} $classes" >> "$CALLS"; fi
wt="$(pwd -P)"; failed=0
[ -n "$pl" ] || pl="$(find "$dir" -path '*/src/test/java/*.java' | sed 's#^\./##; s#/src/test/java/.*##' | sort -u)"
for m in $pl; do
  ran=0
  while IFS= read -r src; do
    while IFS=$'\t' read -r kind cond line mode; do
      [ "$kind" = COMPILE ] || continue
      ! eval "$cond" || continue
      printf '%s\n' "${line//@WT@/$wt}"
      case "$mode" in HANG) sleep 30 ;; OK) exit 0 ;; esac
      if [ "$gradle" -eq 1 ]; then echo "  ${line//@WT@/$wt}"; failed=1; continue 3; fi
      echo "[INFO] BUILD FAILURE"; exit 1
    done < "$src"
  done <<<"$(find "$m/src/test/java" -name '*.java' | sort)"
  for c in ${classes//,/ }; do
    src="$m/src/test/java/${c//.//}.java"; rows=""
    [ -f "$src" ] || continue
    ran=1
    while IFS=$'\t' read -r kind nest name cond; do
      [ "$gradle" -eq 0 ] || name="$(printf '%s' "$name" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g')"
      cn="$c"; [ "$nest" = - ] || cn="$c\$$nest"
      open="<testcase name=\"$name\" classname=\"$cn\" time=\"0.01\""
      case "$kind" in
        T) if eval "$cond"; then rows="$rows  $open/>"$'\n'; else failed=1; rows="$rows  $open>"$'\n'"    <failure message=\"expected: &lt;1&gt;\" type=\"org.opentest4j.AssertionFailedError\"><![CDATA[at $cn]]></failure>"$'\n  </testcase>\n'; fi ;;
        E) if eval "$cond"; then rows="$rows  $open/>"$'\n'; else failed=1; rows="$rows  <testcase classname='$cn' name='$name'"$'\n'"    time='0.01'>"$'\n'"    <error type=\"java.lang.NoSuchMethodError\"><![CDATA[at $cn]]></error>"$'\n  </testcase>\n'; fi ;;
        SKIP) rows="$rows  $open>"$'\n    <skipped message="later"/>\n  </testcase>\n' ;;
        FLAKY) rows="$rows  $open>"$'\n    <flakyFailure message="once" type="x"><stackTrace><![CDATA[at x]]></stackTrace><system-out/></flakyFailure>\n  </testcase>\n' ;;
        ECHO) rows="$rows  $open>"$'\n    <system-out><![CDATA[</system-out></testcase>\n<testcase name="ghost" classname="'"$c"$'">\n<failure>x</failure></testcase>\n<testcase name="'"$name"$'" classname="'"$c"$'"><failure/></testcase>\n]]></system-out>\n    <!-- <failure>x</failure> -->\n  </testcase>\n' ;;
      esac
    done < "$src"
    [ -n "$rows" ] || continue
    mkdir -p "$m/$reports"
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<testsuite name="%s" tests="1">\n  <properties>\n    <property name="java.version" value="21"/>\n  </properties>\n%s</testsuite>\n' "$c" "$rows" > "$m/$reports/TEST-$c.xml"
  done
  [ "$gradle" -eq 0 ] || [ "$ran" -eq 1 ] || { echo "> No tests found for given includes: [$classes](--tests filter)"; failed=1; }
done
[ "$ignore" -eq 1 ] || exit "$failed"
exit 0
EOF
}
FLAGS="-Dtest={classes} -Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false"
runner() { # runner <when glob> [<timeoutSeconds>] -> a junit-xml entry; a glob `<module>/*` runs that module alone
  local pl=""; case "$1" in [a-z]*/\*) pl="-pl ${1%/\*} " ;; esac
  printf '{"when":["%s"],"format":"junit-xml","command":"bash tools/fake-mvn.sh -B test %s%s"%s}' "$1" "$pl" "$FLAGS" "${2:+,\"timeoutSeconds\":$2}"
}
gradle_runner() { # gradle_runner <when glob> -> a junit-xml entry; a glob `<dir>/*` runs the build in that directory
  local p=""; case "$1" in [a-z]*/\*) p="-p ${1%/\*} " ;; esac
  printf '{"when":["%s"],"format":"junit-xml","command":"bash tools/fake-gradle.sh %stest --rerun {classes} --continue"}' "$1" "$p"
}
ju_fixture() { # ju_fixture <case> <ACs, as '1 2'> <runners, comma-joined>
  local ids="" ti="" n
  for n in $2; do ids="$ids AC-$n"; ti="${ti}AC-$n: the named tests fail without the change"$'\n'; done
  FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"commands\":{\"main\":{\"test\":\"true\",\"testSupport\":[\"*/Helper.java\"],\"testRunners\":[$3]}}}" \
    fixture "$1" "- true" $'\n## Test intent\n\nACs:'"$ids"$'\n\n'"$ti"
  sed 's/^Receipt: v3$/Receipt: v4/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
  mkdir -p "$d/main/tools"; fake_tool "$d/calls" > "$d/main/tools/fake-mvn.sh"; cp "$d/main/tools/fake-mvn.sh" "$d/main/tools/fake-gradle.sh"
  printf 'target/\ntest-results/\n' >> "$d/main/.gitignore"
  git -C "$d/main" add -A && git -C "$d/main" commit -qm "the fake build tools" && git -C "$d/main" push -q origin main 2>/dev/null
  : > "$d/calls"; mkdir -p "$FAKE_GH/tree-1/src"; echo fixed > "$FAKE_GH/tree-1/src/a.ts"
}
ju_file() { # ju_file <path under the build's tree> <line> ...
  local p="$FAKE_GH/tree-1/$1"; shift; mkdir -p "$(dirname "$p")"; printf '%s\n' "$@" > "$p"
}
ju_stale() { # ju_stale <module> <class> <method> <inner xml> — a report an earlier run left in the module's ignored target/
  ju_file "$1/target/surefire-reports/TEST-old.$2.xml" "<testsuite><testcase name=\"$3\" classname=\"$2\">$4</testcase></testsuite>"
}
ju_plan() { printf '# Plan\n\n## 1. Tests\n\n%s\n' "$1" > "$FAKE_GH/plan-1.md"; }
J_LOG() { cat "$(SD)/fails-without-1.1.log" 2>/dev/null; }
A=AC
red()  { grep -qF -- "RED: $A-$1 — $2" <<<"$(J_LOG)"; }
okay() { grep -qF -- "ok: $A-$1 — $2 fails on the record commit's tree" <<<"$(J_LOG)"; }
line() { grep -qF -- "$1" <<<"$(J_LOG)"; }
show() { J_LOG | grep -E "$1" | tr '\n' '|' | cut -c1-1500; }
TAB=$'\t'; FIXED="grep -qx fixed src/a.ts"
t() { local IFS="$TAB"; printf '%s' "$*"; }
ERR="cannot find symbol"

# (rows) every per-method judgment, from one call over the classes that have a name
ju_fixture rows "1 2 3 4 5" "$(runner 'core/*')"
O=core/src/test/java/com/x/OrderTest.java; G=core/src/test/java/com/x/GoneTest.java
KT=core/src/test/kotlin/com/x/KotTest.kt; IT=core/src/it/java/com/x/ItTest.java
ju_file "$O" "$(t T - fails "$FIXED")" "$(t E - errors "$FIXED")" "$(t T - passes true)" "$(t SKIP - later)" "$(t FLAKY - flaky)" "$(t ECHO - prints)" \
  "$(t T Inner inner "$FIXED")" "$(t T 'Inner$Deep' deep "$FIXED")" "$(t T Inner nestedPasses true)" \
  "$(t T - 'mixed(int)[1]' true)" "$(t T - 'mixed(int)[2]' "$FIXED")" "$(t T - 'mixed(int)[3]' true)" "$(t T - 'allPass(int)[1]' true)" "$(t T - 'allPass(int)[2]' true)" \
  "$(t T - 'over(int)' true)" "$(t T - 'over(String)' "$FIXED")" "$(t T - 'four[0]' "$FIXED")" "$(t T - 'old{int}[1]' "$FIXED")" "$(t T - failsToo false)"
ju_file "$G" "// no test"; ju_file "$KT" "x"; ju_file "$IT" "x"
ju_stale core com.x.OrderTest stale '<failure/>'
ju_plan "- [ ] 1.1 files with no class name ($KT::a, $IT::a) [$A-1]
- [ ] 1.2 rows ($O::fails, $O::errors, $O::passes, $O::later, $O::missing, $G::a, $O::flaky, $O::stale) [$A-2]
- [ ] 1.3 nested ($O::\`Inner > inner\`, $O::\`Inner > Deep > deep\`, $O::inner, $O::\`Inner > nestedPasses\`, $O::\`Deep > deep\`) [$A-3]
- [ ] 1.4 folds ($O::mixed, $O::allPass, $O::over, $O::four, $O::old, $O::fail) [$A-4]
- [ ] 1.5 captured output ($O::ghost, $O::prints) [$A-5]"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(rows) red methods on the last checks-red attempt"
W="was not run: testRunners[0] (core/*) has format junit-xml, which selects tests by class, and only src/test/java/**/*.java maps to a class"
red 1 "$KT::a $W" && red 1 "$IT::a $W" && [ "$(cat "$d/calls")" = "call y core com.x.OrderTest,com.x.GoneTest" ] \
  && ok "(rows) a Kotlin file and a file outside src/test/java are red, and the one call names neither" || bad "(rows) no class name: $(show 'was not run') calls: $(tr '\n' '|' < "$d/calls")"
okay 2 "$O::fails" && okay 2 "$O::errors" && red 2 "$O::passes passes on the record commit's tree" && red 2 "$O::flaky passes on" \
  && ok "(rows) a failure and an error are ok; a pass and a flaky pass are red" || bad "(rows) rows: $(show 'fails|errors|passes|flaky')"
red 2 "$O::later is skipped on" && red 2 "$O::missing did not run on" && red 2 "$G::a was not collected" \
  && ok "(rows) a skipped method, a method with no row and a class with no row are red for three reasons" || bad "(rows) no result: $(show 'later|missing|GoneTest')"
red 2 "$O::stale did not run on" && ok "(rows) a report from an earlier run is not read" || bad "(rows) stale: $(show stale)"
okay 3 "$O::Inner > inner" && okay 3 "$O::Inner > Deep > deep" && red 3 "$O::Inner > nestedPasses passes on" \
  && red 3 "$O::inner did not run on" && red 3 "$O::Deep > deep did not run on" \
  && ok "(rows) a nested case is judged by its own class's rows, and a bare one by the top class's" || bad "(rows) nested: $(show ' > |::inner')"
okay 4 "$O::mixed" && red 4 "$O::allPass passes on" && okay 4 "$O::over" && okay 4 "$O::four" && okay 4 "$O::old" && red 4 "$O::fail did not run on" \
  && ok "(rows) invocations and overloads fold into their method, matched by its whole name" || bad "(rows) folds: $(show 'mixed|allPass|over|four|old|::fail ')"
red 5 "$O::ghost did not run on" && red 5 "$O::prints passes on" \
  && ok "(rows) a testcase element in captured output or a comment is not a row" || bad "(rows) output: $(show 'ghost|prints')"
P="$(cat "$FAKE_GH/prompt-1.txt" 2>/dev/null)"
grep -qF '(api/src/test/java/com/x/OrderTest.java::rejectsDuplicate)' <<<"$P" && grep -qF '(api/src/test/java/com/x/OrderTest.java::`WhenPaid > refunds`)' <<<"$P" \
  && ok "(rows) the build prompt shows the plain and the @Nested form of a case" || bad "(rows) prompt: $(grep -c 'junit-xml' <<<"$P") junit-xml line(s)"
! grep -qF 'Gradle' <<<"$P" && ! grep -qF '@DisplayName' <<<"$P" && grep -qF 'All invocations of a parameterized test, and all overloads of a method, count as one test.' <<<"$P" \
  && ok "(rows) with only a Maven runner the prompt carries no Gradle rule" || bad "(rows) Gradle text: $(grep -o '.\{60\}Gradle.\{60\}' <<<"$P")"

# (modules) two modules in one call that exits 0 with failed rows
ju_fixture modules "1" "$(runner '*.java')"
AT=api/src/test/java/com/a/ApiTest.java; WB=web/src/test/java/com/b/WebTest.java
ju_file "$AT" "$(t T - one "$FIXED")" "$(t T - two "$FIXED")"; ju_file "$WB" "$(t T Page shows "$FIXED")"
ju_plan "- [ ] 1.1 both modules ($AT::one, $AT::two, $WB::\`Page > shows\`) [$A-1]"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(modules) failed rows from a call that exits 0"
[ "$(cat "$d/calls")" = "call y all com.a.ApiTest,com.b.WebTest" ] \
  && ok "(modules) three cases in two classes make one call, each class named once" || bad "(modules) calls: $(tr '\n' '|' < "$d/calls")"
okay 1 "$AT::one" && okay 1 "$AT::two" && okay 1 "$WB::Page > shows" \
  && ok "(modules) the tests of both modules are judged" || bad "(modules) log: $(show "$A-1")"
C="$(SD)/fails-without-1.1-record-1"
[ -f "$C/api/target/surefire-reports/TEST-com.a.ApiTest.xml" ] && [ -f "$C/web/target/surefire-reports/TEST-com.b.WebTest.xml" ] \
  && ok "(modules) each module's report is copied into the run's state" || bad "(modules) copies: $(find "$(SD)" -name 'TEST-*' | tr '\n' '|')"

# (compile) test code that does not compile there: account ran before the broken module and is judged by its row, web was never
# reached; kit breaks on a testSupport file, in javac's form
ju_fixture compile "1 2" "$(runner 'kit/*'),$(runner '*.java')"
BT=account/src/test/java/com/c/BaseTest.java; KIT=kit/src/test/java/com/k/KitTest.java; H=kit/src/test/java/com/k/Helper.java
ju_file "$AT" "$(t COMPILE "$FIXED" "[ERROR] @WT@/$AT:[12,5] $ERR")" "$(t T - one true)" "$(t T - two true)"
ju_file "$BT" "$(t T - ran "$FIXED")"; ju_file "$WB" "$(t T Page shows true)"
ju_file "$KIT" "$(t T - helped true)"; ju_file "$H" "$(t COMPILE "$FIXED" "$H:12: error: $ERR")"
ju_stale api com.a.ApiTest one ''
ju_plan "- [ ] 1.1 the broken module and its neighbors ($AT::one, $AT::two, $BT::ran, $WB::\`Page > shows\`) [$A-1]
- [ ] 1.2 the broken helper ($KIT::helped) [$A-2]"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(compile) pending tests that pass at the head"
[ "$(J_LOG | grep -c "does not compile on the record commit's tree: ")" -eq 2 ] \
  && line "compile: testRunners[1] (*.java) does not compile on the record commit's tree: [ERROR] " && line "/$AT:[12,5] $ERR" \
  && line "compile: testRunners[0] (kit/*) does not compile on the record commit's tree: $H:12: error: $ERR" \
  && ok "(compile) one note per runner quotes the compiler error" || bad "(compile) notes: $(show '^compile')"
line "pending: $A-1 — $AT::one: " && line "pending: $A-1 — $AT::two: " && line "pending: $A-1 — $WB::Page > shows: " && line "pending: $A-2 — $KIT::helped: " \
  && okay 1 "$BT::ran" && ! line "pending: $A-1 — $BT::ran" \
  && ok "(compile) each test with no row is pending, and a test with a row is judged by it" || bad "(compile) pending: $(show 'pending|ran')"
[ "$(sort "$d/calls" | tr '\n' '|')" = "call fixed all com.a.ApiTest,com.b.WebTest|call fixed kit com.k.KitTest|call y all com.a.ApiTest,com.c.BaseTest,com.b.WebTest|call y kit com.k.KitTest|" ] \
  && line "ok: $A-1 — $AT::one passes at the head" && line "ok: $A-2 — $KIT::helped passes at the head" \
  && ok "(compile) the head leg runs the pending tests only, and they pass there" || bad "(compile) head: $(show 'at the head') calls: $(tr '\n' '|' < "$d/calls")"
grep -qF "fails without the change: $A-1 file-level — $AT::one: its runner's test code does not compile on the record commit's tree; the test passes at the head" "$FAKE_GH/pr-body.md" \
  && ok "(compile) the run block labels a pending test file-level, with the reason" || bad "(compile) run block: $(grep 'without the change' "$FAKE_GH/pr-body.md" | tr '\n' '|')"

# (broken) calls that leave no report: only an error for a file the check applied makes a test pending, and it must pass at the head
MODS="late other quiet warn zero hang"; RUNNERS=""
for m in $MODS; do n=""; [ "$m" != hang ] || n=2; RUNNERS="$RUNNERS${RUNNERS:+,}$(runner "$m/*" $n)"; done
ju_fixture broken "1 2 3 4 5 6" "$RUNNERS"
f_of() { printf '%s/src/test/java/com/x/XTest.java' "$1"; }
b_file() { ju_file "$(f_of "$1")" "$(t COMPILE "$2" "$3" "${4:-}")" "$(t T - a "${5:-true}")"; }
b_file late "$FIXED" "[ERROR] @WT@/$(f_of late):[3,1] $ERR" "" false
b_file other false "[ERROR] @WT@/other/src/main/java/com/x/App.java:[3,1] $ERR"
b_file quiet false "[ERROR] @WT@/copy/$(f_of quiet):[3,1] $ERR"
b_file warn false "[WARNING] @WT@/$(f_of warn):[3,1] ERROR is deprecated"
b_file zero false "[ERROR] @WT@/$(f_of zero):[3,1] $ERR" OK
b_file hang false "[ERROR] @WT@/$(f_of hang):[3,1] $ERR" HANG
PLAN=""; n=0; for m in $MODS; do n=$((n + 1)); PLAN="$PLAN- [ ] 1.$n $m ($(f_of "$m")::a) [$A-$n]"$'\n'; done
ju_plan "$PLAN"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(broken) calls with no report"
line "pending: $A-1 — $(f_of late)::a" && red 1 "$(f_of late)::a does not pass at the head" \
  && ok "(broken) a pending test that fails at the head is red" || bad "(broken) late: $(show late)"
N="left no readable report in target/surefire-reports of its modules on the record commit's tree"
red 2 "testRunners[1] (other/*) $N (exit 1)" && red 3 "testRunners[2] (quiet/*) $N" \
  && ok "(broken) an error for an untagged file, or for the same path in another module, is one red of the runner" || bad "(broken) untagged: $(show 'other|quiet')"
red 4 "testRunners[3] (warn/*) $N" && red 5 "testRunners[4] (zero/*) $N (exit 0)" && red 6 "testRunners[5] (hang/*) did not finish within 2s" \
  && [ "$(J_LOG | grep -c '^pending: ')" -eq 1 ] && [ "$(J_LOG | grep -c '^RED: ')" -eq 6 ] \
  && ok "(broken) a compiler warning, a call that exits 0 and a timeout do not make a test pending" || bad "(broken) others: $(show 'warn|zero|hang')"

# (gradle-rows) Gradle's rows carry the display name; the build is in a subdirectory. A second runner leaves no report
ju_fixture gradle-rows "1 2 3" "$(gradle_runner 'quiet/*'),$(gradle_runner '*.java')"
O=backend/core/src/test/java/com/x/OrderTest.java; Q="$(f_of quiet)"
XML='x<y && y>z "quoted"'; ENTITY='writes &lt; as text'
ju_file "$O" "$(t T - 'plain()' "$FIXED")" "$(t T - 'typed(int, int[])' "$FIXED")" "$(t T - 'indexed(int)[1]' true)" "$(t T - 'indexed(int)[2]' "$FIXED")" "$(t T - 'four[0]' "$FIXED")" \
  "$(t T - 'allPass(int)[1]' true)" "$(t T - 'allPass(int)[2]' true)" "$(t T Inner 'plain()' true)" "$(t T Inner 'inner()' "$FIXED")" \
  "$(t T - 'refunds a paid order' "$FIXED")" "$(t T - 'always works' true)" "$(t SKIP - 'comes later')" "$(t T - "$XML" "$FIXED")" "$(t T - "$ENTITY" "$FIXED")" "$(t T - '[1] amount=5' "$FIXED")" \
  "$(t T - 'refunds(some) orders' "$FIXED")" "$(t T - 'same text' "$FIXED")" "$(t T - 'same text' "$FIXED")" "$(t T - 'both' "$FIXED")" "$(t T - 'both()' "$FIXED")"
ju_file "$Q" "$(t COMPILE false "Could not resolve all files for configuration ':testCompileClasspath'.")" "$(t T - 'a()' true)"
ju_plan "- [ ] 1.1 methods ($O::plain, $O::typed, $O::indexed, $O::four, $O::allPass, $O::\`Inner > inner\`, $O::\`Inner > plain\`) [$A-1]
- [ ] 1.2 display names ($O::\`refunds a paid order\`, $O::\`always works\`, $O::\`comes later\`, $O::\`$XML\`, $O::\`$ENTITY\`, $O::\`[1] amount=5\`, $O::refunds, $O::\`same text\`, $O::both) [$A-2]
- [ ] 1.3 no report ($Q::a) [$A-3]"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(gradle-rows) red tests on the last checks-red attempt"
okay 1 "$O::plain" && okay 1 "$O::typed" && okay 1 "$O::indexed" && okay 1 "$O::four" && red 1 "$O::allPass passes on" \
  && ok "(gradle-rows) a parameter list, an index and both belong to the method, and its rows fold" || bad "(gradle-rows) methods: $(show 'plain|typed|indexed|four|allPass')"
okay 1 "$O::Inner > inner" && red 1 "$O::Inner > plain passes on" \
  && ok "(gradle-rows) a nested case is judged by its own class's rows" || bad "(gradle-rows) nested: $(show 'Inner')"
okay 2 "$O::refunds a paid order" && red 2 "$O::always works passes on" && red 2 "$O::comes later is skipped on" && okay 2 "$O::[1] amount=5" \
  && ok "(gradle-rows) a case that is a display name is judged by that row" || bad "(gradle-rows) display names: $(show 'refunds a|always|later|amount')"
okay 2 "$O::$XML" && okay 2 "$O::$ENTITY" && ok "(gradle-rows) an escaped display name is matched by its own text" || bad "(gradle-rows) escapes: $(show 'quoted|as text')"
red 2 "$O::refunds did not run on" && ok "(gradle-rows) a row that only starts with the method's name is not the method's" || bad "(gradle-rows) prefix: $(show '::refunds ')"
red 2 "$O::same text is ambiguous: 2 rows" && red 2 "$O::both is ambiguous: 2 rows" \
  && ok "(gradle-rows) two rows with the named text, and one beside a method row, are ambiguous" || bad "(gradle-rows) ambiguous: $(show 'same text|both')"
red 3 "testRunners[0] (quiet/*) left no readable report in build/test-results/test of its modules on the record commit's tree (exit 1)" && [ "$(J_LOG | grep -c "^RED: $A-3")" -eq 1 ] \
  && ok "(gradle-rows) a call with no report and no compiler error is one red that names the runner and the directory" || bad "(gradle-rows) quiet: $(show quiet)"
P="$(cat "$FAKE_GH/prompt-1.txt" 2>/dev/null)"
grep -qF '(api/src/test/java/com/x/OrderTest.java::`refunds a paid order`)' <<<"$P" && grep -qF '(api/src/test/java/com/x/OrderTest.java::`[1] amount=5`)' <<<"$P" \
  && ! grep -qF 'For the Maven runners' <<<"$P" && ! grep -qF 'All invocations of a parameterized test' <<<"$P" \
  && ok "(gradle-rows) the build prompt shows how to name a display-named and a parameterized test" || bad "(gradle-rows) prompt: $(grep -c 'Gradle' <<<"$P") Gradle line(s)"

# (gradle-modules) two modules, one of them under a subdirectory, from one call that exits 1; an earlier run left a row that would
# make a named test ambiguous. The Maven runner has no file: the prompt must say which rule is whose
ju_fixture gradle-modules "1" "$(runner 'legacy/*'),$(gradle_runner '*.java')"
WB=backend/web/src/test/java/com/b/WebTest.java
ju_file "$AT" "$(t T - 'one()' "$FIXED")" "$(t T - 'pays twice' "$FIXED")"; ju_file "$WB" "$(t T Page 'shows()' "$FIXED")"
ju_file api/build/test-results/test/TEST-old.xml '<testsuite><testcase name="pays twice" classname="com.a.ApiTest"/></testsuite>'
ju_plan "- [ ] 1.1 both modules ($AT::one, $AT::\`pays twice\`, $WB::\`Page > shows\`) [$A-1]"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(gradle-modules) failed rows from a call that exits 1"
[ "$(cat "$d/calls")" = "call y test --rerun --tests com.a.ApiTest --tests com.b.WebTest --continue" ] \
  && ok "(gradle-modules) three cases in two classes make one call, with --tests once before each class" || bad "(gradle-modules) calls: $(tr '\n' '|' < "$d/calls")"
okay 1 "$AT::one" && okay 1 "$AT::pays twice" && okay 1 "$WB::Page > shows" \
  && ok "(gradle-modules) both modules are judged by this call's reports" || bad "(gradle-modules) log: $(show "$A-1")"
P="$(cat "$FAKE_GH/prompt-1.txt" 2>/dev/null)"
grep -qF 'For the Maven runners, testRunners[0] (legacy/*), all invocations' <<<"$P" && grep -qF 'For the Gradle runners, testRunners[1] (*.java), ' <<<"$P" \
  && ok "(gradle-modules) with both tools the prompt says which rule belongs to which runner" || bad "(gradle-modules) prompt: $(grep -o 'For the [MG][a-z]* runners.\{60\}' <<<"$P" | tr '\n' '|')"

# (gradle-compile) test code that does not compile on the record commit's tree; --continue still runs the other module, and the
# head call exits 1 because that module has no named class then
ju_fixture gradle-compile "1" "$(gradle_runner '*.java')"
ju_file "$AT" "$(t COMPILE "$FIXED" "@WT@/$AT:12: error: $ERR")" "$(t T - 'one()' true)" "$(t T - 'pays twice' true)"; ju_file "$WB" "$(t T - 'ran()' "$FIXED")"
ju_plan "- [ ] 1.1 the broken module and its neighbor ($AT::one, $AT::\`pays twice\`, $WB::ran) [$A-1]"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(gradle-compile) pending tests that pass at the head"
line "compile: testRunners[0] (*.java) does not compile on the record commit's tree: " && line "/$AT:12: error: $ERR" \
  && line "pending: $A-1 — $AT::one: " && line "pending: $A-1 — $AT::pays twice: " && okay 1 "$WB::ran" \
  && ok "(gradle-compile) each test with no row is pending, and a test with a row is judged by it" || bad "(gradle-compile) pending: $(show 'compile|pending|ran')"
[ "$(tail -n 1 "$d/calls")" = "call fixed test --rerun --tests com.a.ApiTest --continue" ] \
  && line "ok: $A-1 — $AT::one passes at the head" && line "ok: $A-1 — $AT::pays twice passes at the head" \
  && ok "(gradle-compile) the head leg runs the pending class, and its tests pass there" || bad "(gradle-compile) head: $(show 'at the head') calls: $(tr '\n' '|' < "$d/calls")"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
