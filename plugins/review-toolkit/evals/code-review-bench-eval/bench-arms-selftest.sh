#!/usr/bin/env bash
# bench-arms-selftest.sh — every arm under arms/ loads through bench.py's own parse_arm and formats with
# the placeholders review_once passes it. A stray brace in an arm otherwise crashes the bench after its
# calibration and checkouts are paid for. No session is spawned: model-free, like the rest of CI.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/bench-arms-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

# load <arms-dir> -> one line per arm: OK|ERR <tab> name <tab> spawn <tab> allow <tab> whether {out} reached the prompt
load() {
  python3 -I - "$HERE" "$1" <<'PY'
import importlib.util, sys
from pathlib import Path
here, arms = Path(sys.argv[1]), Path(sys.argv[2])
spec = importlib.util.spec_from_file_location("bench", here / "bench.py")
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
ph = dict(checkout="/co", base="b0", head="h0", scratch="/s", out="/s/findings.md")
rules = (here / "rules.md").read_text().format(**ph)
for p in sorted(arms.glob("*.md")):
    arm = bench.parse_arm(p)
    try:
        prompt = arm["prompt"].format(rules=rules, **ph)
    except (KeyError, IndexError, ValueError) as e:
        print(f"ERR\t{arm['name']}\t{type(e).__name__}: {e}")
        continue
    print(f"OK\t{arm['name']}\t{arm.get('spawn')}\t{arm.get('allow', '')}\t{int(ph['out'] in prompt)}")
PY
}

echo "== code-review-bench arms =="
out="$(load "$HERE/arms")"; rc=$?
n_files="$(find "$HERE/arms" -name '*.md' -type f | wc -l | tr -d ' ')"
[ "$rc" -eq 0 ] && [ "$(awk -F'\t' '$1 == "OK"' <<<"$out" | wc -l | tr -d ' ')" = "$n_files" ] \
  && ok "all $n_files arms load and format through bench.py" || bad "rc=$rc: $(tr '\n\t' '| ' <<<"$out")"
lane="$(awk -F'\t' '$2 == "lane-review"' <<<"$out")"
[ "$(cut -f1,3 <<<"$lane")" = "$(printf 'OK\tclaude')" ] && [ "$(cut -f5 <<<"$lane")" = 1 ] \
  && ok "lane-review is a claude arm whose prompt names the output file" || bad "lane-review: [$(tr '\t' ' ' <<<"$lane")]"
[ "$(cut -f4 <<<"$lane")" = 'Read,Grep,Glob,Write,Bash(git *)' ] \
  && ok "lane-review runs on the review session's read grants plus Write, with no gh" || bad "lane-review allow: [$(cut -f4 <<<"$lane")]"

printf 'spawn: claude\n---\n{rules}\n\nA JSON example: {"a": 1}\n' > "$T/braced.md"
out="$(load "$T")"
[ "$(cut -f1,2 <<<"$out")" = "$(printf 'ERR\tbraced')" ] && ok "an arm with a literal brace is reported, not loaded" || bad "braced arm: [$(tr '\t' ' ' <<<"$out")]"

rm "$T/braced.md"
printf 'spawn: claude\nplain-review: on\n---\n{rules}\n' > "$T/claims-on.md"
out="$(load "$T" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && grep -qF 'arm claims-on: plain-review: on' <<<"$out" \
  && ok "an arm that declares its plain review on is refused by name" || bad "plain-review: on: rc=$rc [$(tr '\n\t' '| ' <<<"$out")]"

echo "== an arm that declares its plain review off =="
E="$T/evals/code-review-bench-eval"
mkdir -p "$E/data/golden" "$E/data/calibration" "$T/bin" "$T/home" "$T/evals/agent-eval-kit"
cp "$HERE/../agent-eval-kit/run-eval.py" "$T/evals/agent-eval-kit/"
cp -R "$HERE/bench.py" "$HERE/rules.md" "$HERE/arms" "$E/"
cp "$HERE/data/judge-prompt.md" "$E/data/"
: > "$E/changelog.md"
g() { HOME="$T/home" git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false -C "$@"; }
g "$T" init -q pr
g "$T/pr" commit -q --allow-empty -m base; base="$(g "$T/pr" rev-parse HEAD)"
g "$T/pr" commit -q --allow-empty -m head; head="$(g "$T/pr" rev-parse HEAD)"
g "$T/evals" init -q
g "$T/evals" commit -q --allow-empty -m bench
printf 'id\tproject\toriginal_url\tclone_url\tbase\thead\tset\nx-1\tx\tu1\t%s\t%s\t%s\tdev\n' "$T/pr" "$base" "$head" > "$E/data/prs.tsv"
for f in cal_dot_com discourse grafana keycloak; do echo '[]' > "$E/data/golden/$f.json"; done
echo '[{"url": "u1", "comments": [{"comment": "KNOWN-BUG", "severity": "High"}]}]' > "$E/data/golden/sentry.json"
echo '{"x-1": {"golden": ["KNOWN-BUG"], "candidates": ["CALIBRATION-COMMENT"], "golden_matched": [0]}}' > "$E/data/calibration/tool.json"
# A review session runs the shipped plain-review-tools.sh, as review-lead does, and logs its exit code. The first
# judge call on a review keeps the results file that the bench wrote before it. FAKE_NO_USAGE lists the sessions
# (reviewer-<run>, judge-calibration, judge-arm) that report an empty modelUsage: the SDKResultMessage type requires
# the field and allows an empty map (https://code.claude.com/docs/en/agent-sdk/typescript). FAKE_USAGE is the
# modelUsage of a reviewer instead of the requested id alone; the same page documents the map by model name, subagents
# included, and the fields of its ModelUsage values. A review session writes a transcript, its path and line in the shape
# that review-replay-eval/fixture/fake-claude.sh writes; FAKE_NO_TRANSCRIPT writes none.
cat > "$T/bin/claude" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
name="" scratch="" model="" prev="" last="" reported="" sid="" session=judge-calibration
for a in "$@"; do
  case "$prev" in -n) name="$a" ;; --session-id) sid="$a" ;; --add-dir) scratch="$a" ;; --model) model="$a" ;; esac
  prev="$a" last="$a"
done
if [ -n "$name" ]; then
  cat > /dev/null
  bash "$FAKE_TOOLS" > /dev/null 2>&1; echo "$name $?" >> "$FAKE_DIR/sessions"
  # two bench runs in one second share a scratch dir, so an earlier run's file may be there
  if [ -n "${FAKE_NO_FINDINGS:-}" ]; then rm -f "$scratch/findings.md"; else echo "1. REVIEW-COMMENT" > "$scratch/findings.md"; fi
  if [ -z "${FAKE_NO_TRANSCRIPT:-}" ]; then
    mkdir -p "$HOME/.claude/projects/-co"
    jq -cn --arg cwd "$PWD" '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", name: "Bash", input: {command: "git status"}}]}}' > "$HOME/.claude/projects/-co/$sid.jsonl"
  fi
  result="done" session="reviewer-${scratch##*-}" reported="${FAKE_USAGE:-}"
else
  case "$last" in *REVIEW-COMMENT*) session=judge-arm; echo "$model" >> "$FAKE_DIR/arm-judge-calls"; [ -f "$FAKE_DIR/unjudged.json" ] || cp results-*.json "$FAKE_DIR/unjudged.json" ;; esac
  result='{"reasoning": "same", "match": true, "confidence": 0.9}'
fi
case " ${FAKE_NO_USAGE:-} " in *" $session "*) usage='{}' ;; *) usage="${reported:-$(jq -n --arg m "$model" '{($m): {}}')}" ;; esac
jq -n --arg r "$result" --argjson u "$usage" '{type: "result", subtype: "success", result: $r, num_turns: 1, total_cost_usd: 0, modelUsage: $u}'
SH
chmod +x "$T/bin/claude"
bench_rc() {
  env -u SECOND_SHIFT_DEV_PIPELINE_ROOT HOME="$T/home" PATH="$T/bin:$PATH" FAKE_DIR="$T" FAKE_TOOLS="$HERE/../../scripts/plain-review-tools.sh" \
    python3 -I "$E/bench.py" --reviewer-model fake-reviewer --judge-model fake-judge --cache-dir "$T/cache" "$@" > "$T/bench.log" 2>&1
}
bench() {
  bench_rc "$@" || { bad "bench $*: $(tail -n 3 "$T/bench.log" | tr '\n' '|')"; return 1; }
}
# row <arm> -> the src= field of the arm's last row and the field after it, up to model=
row() { awk -F' [|] ' -v a="agent=$1" '$2 == a {r = $4 ($5 ~ /^model=/ ? "" : " " $5)} END {print r}' "$E/changelog.md"; }
bench --arm review-lead-standalone --arm plain
cp "$E"/results-*.json "$T/judged.json"
[ "$(grep -c . "$T/sessions")" = 2 ] && grep -qx 'bench-review-lead-standalone-x-1 1' "$T/sessions" \
  && ok "the review-lead arm's session finds no plain review" || bad "review-lead session: [$(tr '\n' '|' < "$T/sessions")]"
grep -qx 'bench-plain-x-1 0' "$T/sessions" \
  && ok "the plain arm's session still finds it" || bad "plain session: [$(tr '\n' '|' < "$T/sessions")]"
[ "$(row review-lead-standalone)" = 'src=checkout plain-review=off' ] && [ "$(row plain)" = 'src=installed' ] \
  && ok "the review-lead row says plain-review=off, the plain row has no such field" || bad "rows: [$(row review-lead-standalone)] [$(row plain)]"

jq 'del(.arms[]["plain-review"])' "$T/judged.json" > "$T/unrecorded.json"
bench --rescore "$T/unrecorded.json"
[ "$(row review-lead-standalone)" = 'src=checkout plain-review=unrecorded' ] && [ "$(row plain)" = 'src=installed' ] \
  && ok "a results file with no stored form is rescored as unrecorded, for the declaring arm only" || bad "unrecorded: [$(row review-lead-standalone)] [$(row plain)]"

jq 'del(.arms[].src)' "$T/judged.json" > "$T/no-src.json"
bench --rescore "$T/no-src.json"
[ "$(row review-lead-standalone)" = 'src=unrecorded plain-review=off' ] && [ "$(row plain)" = 'src=unrecorded' ] \
  && ok "a results file with no stored source is rescored as src=unrecorded, for every arm" || bad "no src: [$(row review-lead-standalone)] [$(row plain)]"

grep -vE '^(plain-review|plugin-dir):' "$HERE/arms/review-lead-standalone.md" > "$E/arms/review-lead-standalone.md"
for f in judged unjudged; do
  : > "$E/changelog.md"
  bench --rescore "$T/$f.json"
  r="$(row review-lead-standalone)"
  [ "$r" = 'src=checkout plain-review=off' ] \
    && ok "the source and the form stored in the $f results file win over the arm file" || bad "$f: [$r]"
done

# A second cache dir makes the judge run again, so the fake keeps the results file written before it.
cp "$HERE/arms/review-lead-standalone.md" "$E/arms/"
rm -f "$E"/results-*.json "$T/unjudged.json"
bench --arm review-lead-standalone --installed --cache-dir "$T/cache-installed"
bench --rescore "$T/unjudged.json"
[ "$(row review-lead-standalone)" = 'src=installed plain-review=off' ] \
  && ok "an --installed run stopped before the judge is rescored as src=installed, though its arm names a checkout" || bad "installed: [$(row review-lead-standalone)]"

echo "== the blindness scan reads a Workflow's agents =="
# The path and the line have the shape that review-replay-eval/fixture/fake-claude.sh writes for a Workflow's agent.
sid="$(jq -r '.arms["review-lead-standalone"].runs[0].session' "$T/judged.json")"
wf="$T/home/.claude/projects/-co/$sid/subagents/workflows/wf_1"
mkdir -p "$wf"
jq -cn --arg f "$(cd "$E" && pwd -P)/data/golden/sentry.json" \
  '{type: "assistant", message: {role: "assistant", content: [{type: "tool_use", name: "Read", input: {file_path: $f}}]}}' > "$wf/agent-a1.jsonl"
voided() { awk -F' [|] ' -v a="agent=$1" '$2 == a {for (i = 3; i <= NF; i++) if ($i ~ /^voided=/) r = substr($i, 8)} END {print r}' "$E/changelog.md"; }
bench --rescore "$T/judged.json"
grep -qF "voided: x-1 run 1: voided-blindness ['agent-a1.jsonl: Read " "$T/bench.log" \
  && [ "$(voided review-lead-standalone) $(voided plain)" = '1 0' ] \
  && ok "a read of the answer key by a Workflow's agent voids that run and names its transcript" || bad "workflow agent: $(tail -n 4 "$T/bench.log" | tr '\n' '|')"

echo "== a run whose transcript is missing =="
# scored <want> <label> <bench args...>: the status of the plain arm's one run in the results file that the bench wrote,
# whether that run was judged, and the row's voided=
scored() {
  local want="$1" label="$2" got; shift 2
  : > "$E/changelog.md"; rm -f "$E"/results-*.json
  bench "$@"
  got="$(jq -r '.arms.plain.runs[0] | "\(.status) judged=\(has("judged"))"' "$E"/results-*.json) voided=$(voided plain)"
  [ "$got" = "$want" ] && ok "$label" || bad "$label: [$got]"
}
FAKE_NO_TRANSCRIPT=1 scored 'no-transcript judged=false voided=1' "a review that leaves no transcript is not judged" --arm plain
FAKE_NO_TRANSCRIPT=1 FAKE_NO_FINDINGS=1 scored 'no-output judged=false voided=1' "a review with no output and no transcript is no-output" --arm plain
scored 'ok judged=true voided=0' "a review that leaves a transcript is judged" --arm plain
cp "$E"/results-*.json "$T/clean.json"
own="$T/home/.claude/projects/-co/$(jq -r '.arms.plain.runs[0].session' "$T/clean.json").jsonl"
jq --arg h "$(basename "$own"): Bash gh api x" '.arms.plain.runs[0] += {status: "voided-blindness", violations: [$h]}' "$T/clean.json" > "$T/voided.json"
scored 'ok judged=true voided=0' "a rescore clears a void when the transcript is there and holds no hit" --rescore "$T/voided.json"
mv "$own" "$T/own.jsonl"
scored 'no-transcript judged=false voided=1' "a rescore of an ok run with no transcript" --rescore "$T/clean.json"
cp "$E"/results-*.json "$T/unchecked.json"
scored 'voided-blindness judged=false voided=1' "a rescore keeps a void whose transcript is gone" --rescore "$T/voided.json"
[ "$(jq -c '.arms.plain.runs[0].violations' "$E"/results-*.json)" = "$(jq -c '.arms.plain.runs[0].violations' "$T/voided.json")" ] \
  && ok "the kept void keeps its stored hits" || bad "stored hits: $(jq -c '.arms.plain.runs[0].violations' "$E"/results-*.json)"
mv "$T/own.jsonl" "$own"
scored 'ok judged=true voided=0' "a rescore where the transcript is again decides a no-transcript run" --rescore "$T/unchecked.json"
mv "$(jq -r '.arms.plain.runs[0].scratch' "$T/clean.json")/findings.md" "$T/findings.md"
scored 'no-output judged=false voided=1' "a cleared void whose run wrote nothing is no-output" --rescore "$T/voided.json"

echo "== a session whose CLI reports no model usage =="
# models -> the model= and judge= fields of the changelog's rows, one row per line
models() { awk -F' [|] ' '{r = ""; for (i = 2; i <= NF; i++) if ($i ~ /^(model|judge)=/) r = r (r ? " " : "") $i; print r}' "$E/changelog.md"; }
# refused <side> <label> <bench args...>: exit 1, a message that names the side, and no row
refused() {
  local side="$1" label="$2" rc; shift 2
  : > "$E/changelog.md"
  bench_rc "$@"; rc=$?
  [ "$rc" -eq 1 ] && grep -qxF "[bench] cannot compare families: the CLI named no model for the $side" "$T/bench.log" && [ ! -s "$E/changelog.md" ] \
    && ok "$label" || bad "$label: rc=$rc rows=[$(models)] $(tail -n 3 "$T/bench.log" | tr '\n' '|')"
}
# recorded <want> <label> <bench args...>: one row with these models
recorded() {
  local want="$1" label="$2"; shift 2
  : > "$E/changelog.md"
  bench "$@"
  [ "$(models)" = "$want" ] && ok "$label" || bad "$label: rows=[$(models)]"
}
export FAKE_NO_USAGE=reviewer-1
refused reviewer "an arm with no resolved reviewer is refused" --arm plain
refused reviewer "a requested id that has a family does not stand in for the resolved one" --arm plain --reviewer-model claude-demo-x
recorded 'model=unresolved judge=fake-judge' "--allow-same-family lifts the refusal, and the row says model=unresolved" --arm plain --allow-same-family
FAKE_NO_FINDINGS=1 recorded 'model=unresolved judge=fake-judge' "an arm with no scorable run still gets its row" --arm plain
FAKE_NO_USAGE=reviewer-2
recorded 'model=fake-reviewer+unresolved judge=fake-judge' "an arm with one resolved run is compared on that id, and its row shows both" --arm plain --runs 2
# same_family <label> <bench args...>: exit 1 on the family comparison, and no row
same_family() {
  local label="$1" rc; shift
  : > "$E/changelog.md"
  bench_rc "$@"; rc=$?
  [ "$rc" -eq 1 ] && grep -qF 'equals reviewer family' "$T/bench.log" && [ ! -s "$E/changelog.md" ] \
    && ok "$label" || bad "$label: rc=$rc rows=[$(models)] $(tail -n 3 "$T/bench.log" | tr '\n' '|')"
}
same_family "an unresolved run does not hide a resolved run of the judge's family" --arm plain --runs 2 --reviewer-model claude-demo-x --judge-model claude-demo-y
FAKE_NO_USAGE="judge-calibration judge-arm"
refused judge "an arm with no resolved judge is refused" --arm plain --cache-dir "$T/cache-judge"
recorded 'model=fake-reviewer judge=unresolved' "--allow-same-family records an unresolved judge" --arm plain --cache-dir "$T/cache-judge" --allow-same-family
FAKE_NO_USAGE=""
recorded 'model=fake-reviewer judge=fake-judge' "a verdict of an unresolved judge is not cached, so a later run resolves it" --arm plain --cache-dir "$T/cache-judge"
bench --calibration-only --cache-dir "$T/cache-calibrated"
FAKE_NO_USAGE=judge-arm
refused judge "a judge id cached at calibration does not stand in for the sessions that score the arm" --arm plain --cache-dir "$T/cache-calibrated"
recorded 'model=fake-reviewer judge=unresolved' "the row names the judge of the arm, not of the calibration" --arm plain --cache-dir "$T/cache-calibrated" --allow-same-family
unset FAKE_NO_USAGE
export FAKE_USAGE='{"claude-other-y": {}}'
same_family "a review that ran on another model than the requested id is compared on the reported one" --arm plain --reviewer-model claude-demo-x --judge-model claude-other-z
recorded 'model=claude-other-y judge=fake-judge' "the row names the reported model, not the requested id" --arm plain --reviewer-model claude-demo-x
FAKE_USAGE='{"claude-helper-x": {"inputTokens": 800, "outputTokens": 90, "cacheReadInputTokens": 0, "costUSD": 0.01},
  "claude-other-y": {"inputTokens": 12, "outputTokens": 5296, "cacheReadInputTokens": 429050, "costUSD": 0.93}}'
same_family "a subagent with more uncached input does not hide the model that ran the review from the gate" --arm plain --reviewer-model claude-demo-x --judge-model claude-other-z
recorded 'model=claude-other-y judge=fake-judge' "the row names the model that ran the review, not its subagent's" --arm plain --reviewer-model claude-demo-x
unset FAKE_USAGE

echo "== a refusal that the known ids decide costs no judge call on the arm =="
# judge_calls <want> <label>: how many sessions judged a comment of the arm since the last call
judge_calls() {
  local got=0
  [ ! -f "$T/arm-judge-calls" ] || got="$(grep -c . "$T/arm-judge-calls")"
  rm -f "$T/arm-judge-calls"
  [ "$got" = "$1" ] && ok "$2" || bad "$2: $got calls"
}
rm -f "$T/arm-judge-calls"
same_family "a judge of the reviewer's family is refused with no cached verdict" --arm plain --reviewer-model claude-demo-x --judge-model claude-demo-y --cache-dir "$T/cache-early"
judge_calls 0 "the same-family refusal comes before the arm is judged"
export FAKE_NO_USAGE=reviewer-1
refused reviewer "an unresolved reviewer is refused with no cached verdict" --arm plain --cache-dir "$T/cache-early"
judge_calls 0 "the unresolved-reviewer refusal comes before the arm is judged"
FAKE_NO_USAGE=judge-arm
refused judge "an unresolved judge of the arm is refused with no cached verdict" --arm plain --cache-dir "$T/cache-early"
judge_calls 1 "only the arm's own judge session can show that it is unresolved"
unset FAKE_NO_USAGE

echo "== the kit's quota stop =="
out="$(python3 -I - "$HERE" <<'PY'
import importlib.util, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("bench", Path(sys.argv[1]) / "bench.py")
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
for text in ("You've hit your session limit · resets 3pm", "Claude usage limit reached", "LGTM, no findings"):
    try:
        bench.kit.check_rate_limit(text, "selftest")
        print("pass")
    except bench.kit.RateLimitedError:
        print("stop")
PY
)"
[ "$(tr '\n' ' ' <<<"$out")" = "stop stop pass " ] \
  && ok "a session-limit or usage-limit message stops the run; a review does not" || bad "quota stop: [$(tr '\n' ' ' <<<"$out")]"

echo "== one comment, one known bug =="
out="$(python3 -I - "$HERE" "$T" <<'PY'
import asyncio, importlib.util, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("bench", Path(sys.argv[1]) / "bench.py")
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
def run(verdicts, n_golden, cands):
    async def fake_judge(cfg, golden, cand, sem):
        conf = verdicts.get((golden, cand))
        return {"match": conf is not None, "confidence": conf or 0.0, "judge_resolved": "fake"}
    bench.judge_pair = fake_judge
    golden = [{"comment": f"g{i}"} for i in range(n_golden)]
    judged = asyncio.run(bench.judge_review({}, golden, cands, None))
    s = bench.score(golden, judged)
    return f"{judged['golden_matched']} tp={s['tp']} fp={s['fp']} fn={s['fn']}"
print(run({("g0", "c0"): 0.9, ("g1", "c0"): 0.8}, 2, ["c0"]))
print(run({("g0", "c0"): 0.9, ("g1", "c0"): 0.8, ("g1", "c1"): 0.6}, 2, ["c0", "c1"]))
data = Path(sys.argv[2])
(data / "calibration").mkdir()
(data / "calibration" / "published.json").write_text(
    '{"pr": {"golden": ["g0", "g1", "g2"], "candidates": ["c0"], "golden_matched": [0, 0, null]}}')
run({("g0", "c0"): 0.9, ("g1", "c0"): 0.8}, 0, [])
cal = asyncio.run(bench.calibrate({"data": data}, [{"id": "pr"}], None))
print(f"{cal['agree']}/{cal['total']}")
PY
)"
[ "$(sed -n 1p <<<"$out")" = "[0, None] tp=1 fp=0 fn=1" ] \
  && ok "a comment the judge matches to two known bugs is credited once, to its most confident match" || bad "one comment, two bugs: [$(sed -n 1p <<<"$out")]"
[ "$(sed -n 2p <<<"$out")" = "[0, 1] tp=2 fp=0 fn=0" ] \
  && ok "a known bug whose best comment is already taken is credited to its next match" || bad "taken match: [$(sed -n 2p <<<"$out")]"
[ "$(sed -n 3p <<<"$out")" = "3/3" ] \
  && ok "a judge that agrees with published verdicts crediting one comment to two known bugs calibrates at full agreement" || bad "calibration: [$(sed -n 3p <<<"$out")]"

echo "bench-arms-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
