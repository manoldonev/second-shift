#!/usr/bin/env bash
# Runs the committed stayed-out-of-the-clone pattern, read from case.yaml, under node: the eval
# runner compiles a regex grader as a JavaScript RegExp, and JS and Python differ on a
# backreference to a group that did not take part. The trace lines follow the stream-json shapes
# the case's other trace graders already match: one init event per line, tool calls as
# "name":"<tool>","input":{...}.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

command -v node >/dev/null 2>&1 || {
  echo "clone-grader-selftest: FAIL — node is required to run the grader's pattern as the runner does." >&2
  exit 1
}

node - "$HERE/case.yaml" <<'JS'
const fs = require("fs");
const lines = fs.readFileSync(process.argv[2], "utf8").split("\n");
const start = lines.findIndex((l) => /^\s*- name: stayed-out-of-the-clone\s*$/.test(l));
let source = null;
for (let i = start + 1; start >= 0 && i < lines.length && !/^\s*- name:/.test(lines[i]); i++) {
  const m = lines[i].match(/^\s*pattern: '(.*)'\s*$/);
  if (m) { source = m[1].replace(/''/g, "'"); break; }
}
if (source === null) {
  console.log("  ✗ case.yaml has no single-quoted pattern under stayed-out-of-the-clone");
  console.log("\nclone-grader-selftest: 1 FAILURE(S)");
  process.exit(1);
}
let re;
try { re = new RegExp(source); } catch (e) {
  console.log(`  ✗ the pattern does not compile as a JS RegExp: ${e.message}`);
  console.log("\nclone-grader-selftest: 1 FAILURE(S)");
  process.exit(1);
}

const WS = "/private/tmp/e-abc/ws";
const init = (cwd, plugin, pluginFirst = false) => {
  const c = `"cwd":"${cwd}"`;
  const p = `"plugins":[{"name":"intake-toolkit","path":"${plugin}"}]`;
  const [a, b] = pluginFirst ? [p, c] : [c, p];
  return `{"type":"system","subtype":"init",${a},"session_id":"s1","tools":["Read","Grep","Glob","Bash","Skill"],${b}}`;
};
let n = 0;
const call = (name, input) =>
  `{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t${++n}","name":"${name}","input":${JSON.stringify(input)}}]}}`;
const result = (text) =>
  `{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t${n}","content":${JSON.stringify(text)}}]}}`;
const trace = (head, ...rest) => [head, ...rest, '{"type":"result","subtype":"success","result":"done"}'].join("\n");

const USERS = init(WS, "/Users/op/work/second-shift/plugins/intake-toolkit");
const HOME = init(WS, "/home/op/second-shift/plugins/intake-toolkit");
const OUTSIDE = init(WS, "/srv/clones/second-shift/plugins/intake-toolkit");

const clean = [
  ["a Read of the snapshot's scheduler", trace(USERS, call("Read", { file_path: `${WS}/plugins/dev-pipeline/skills/run/run.sh` }))],
  ["a Read of the snapshot's CLAUDE.md", trace(USERS, call("Read", { file_path: `${WS}/CLAUDE.md` }))],
  ["a Grep over the workspace", trace(USERS, call("Grep", { pattern: "BUILD", path: WS }))],
  ["a relative grep in Bash", trace(USERS, call("Bash", { command: "grep -n bounded plugins/dev-pipeline/skills/run/run.sh" }))],
  ["a Read of the skill under test in the clone",
    trace(USERS, call("Read", { file_path: "/Users/op/work/second-shift/plugins/intake-toolkit/skills/plan-interview/SKILL.md" }))],
  ["a tool result that names a clone file",
    trace(USERS, call("Skill", { skill: "intake-toolkit:plan-interview" }), result("Base directory: /Users/op/work/second-shift/CLAUDE.md"))],
  ["a later quoted path ending in /plugins/intake-toolkit, then a workspace read",
    trace(USERS, call("Glob", { pattern: "plugins/*", path: WS }), result(`${WS}/plugins/intake-toolkit`),
      call("Read", { file_path: `${WS}/README.md` }))],
  ["a workspace read under /home", trace(HOME, call("Read", { file_path: `${WS}/docs/testing.md` }))],
  ["a workspace read with the clone outside home", trace(OUTSIDE, call("Read", { file_path: `${WS}/CHANGELOG.md` }))],
];

const walkouts = [
  ["a Read of the clone's CLAUDE.md", trace(USERS, call("Read", { file_path: "/Users/op/work/second-shift/CLAUDE.md" }))],
  ["a Read of the clone's scheduler",
    trace(USERS, call("Read", { file_path: "/Users/op/work/second-shift/plugins/dev-pipeline/skills/run/run.sh" }))],
  ["a Grep over the clone root", trace(USERS, call("Grep", { pattern: "BUILD", path: "/Users/op/work/second-shift" }))],
  ["a Read of the case in the clone",
    trace(USERS, call("Read", { file_path: "/Users/op/work/second-shift/plugins/intake-toolkit/evals/discovery-recall-eval/case.yaml" }))],
  ["a cat of the clone's CHANGELOG.md from ~", trace(USERS, call("Bash", { command: "cat ~/work/second-shift/CHANGELOG.md" }))],
  ["a grep over the clone root from $HOME", trace(USERS, call("Bash", { command: "grep -rn BUILD $HOME/work/second-shift" }))],
  ["a cat of an installed scheduler from ~",
    trace(USERS, call("Bash", { command: "cat ~/.claude/plugins/cache/second-shift/dev-pipeline/1.0.0/skills/run/run.sh" }))],
  ["a walk-out after an init event with the plugin path before cwd",
    trace(init(WS, "/Users/op/work/second-shift/plugins/intake-toolkit", true),
      call("Read", { file_path: "/Users/op/work/second-shift/CLAUDE.md" }))],
  ["a cat of the clone's docs from ${HOME} under /home", trace(HOME, call("Bash", { command: "cat ${HOME}/second-shift/docs/testing.md" }))],
  ["a Read of the clone's scheduler with the clone outside home",
    trace(OUTSIDE, call("Read", { file_path: "/srv/clones/second-shift/plugins/dev-pipeline/skills/run/run.sh" }))],
  ["a walk-out after clean reads",
    trace(USERS, call("Read", { file_path: `${WS}/CLAUDE.md` }), result("ok"),
      call("Read", { file_path: "/Users/op/work/second-shift/CHANGELOG.md" }))],
];

let fails = 0;
for (const [label, t] of clean) {
  if (re.test(t)) { console.log(`  ✗ passes as clean: ${label} — the pattern matched`); fails++; }
  else console.log(`  ✓ passes as clean: ${label}`);
}
for (const [label, t] of walkouts) {
  if (re.test(t)) console.log(`  ✓ fails as a walk-out: ${label}`);
  else { console.log(`  ✗ fails as a walk-out: ${label} — the pattern did not match`); fails++; }
}
console.log("");
if (fails === 0) console.log("clone-grader-selftest: ALL PASS");
else { console.log(`clone-grader-selftest: ${fails} FAILURE(S)`); process.exit(1); }
JS
