#!/usr/bin/env node
// sweep.mjs — reads the session transcripts of one Claude directory, and writes one masked digest for each
// session that ran second-shift, the problems that need a ruling, and one report.
//
// Usage: node sweep.mjs [days]                   sweeps the period, 7 days by default
//        node sweep.mjs report <sweep folder>    checks rulings.json in the newest sweep folder and writes the report
//        node sweep.mjs patterns [sessions]      prepares a search for patterns in the digests of the newest sweep, in up
//                                                to 100 sessions. It replaces an earlier one of that sweep
//        node sweep.mjs patterns check <notes|patterns|verdicts> <sweep folder>
//                                                checks what the agents of that stage wrote, and prepares the next stage.
//                                                The last stage puts the patterns in the history and writes their report
//
// Reads  ${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<project>/<session>.jsonl and <session>/subagents/**/agent-*.jsonl,
// and the state of issues of second-shift through `gh issue view`. The check of patterns reads all issues of second-shift
// through `gh issue list`, and the installed plugins. Outside the Claude directory the sweep reads the run logs of
// run.sh, <checkout>/.claude/pipeline-state/run-<ticket>/<run id>/, of only the launches that a build or a review session
// of the period names: its verdicts, their checks, and the cost in its result files. Of these it keeps the pointer, the
// time and a hash of the repo and the ticket in the history, the totals in the report, and masked blocker lines of a
// ticket whose reviews do not converge in candidates.json.
// Writes ${CLAUDE_CONFIG_DIR:-~/.claude}/second-shift/sweeps/ and nothing else:
//   key.json                          stand-in -> real name, the only file with a real name in it
//   history.json                      every problem seen, with its ruling and the pointers of its hits
//   <time>/candidates.json
//   <time>/rulings.json               written by the session, only read here
//   <time>/report.md                  by the first form only when no problem needs a ruling
//   <time>/digests/<session>.json
//   <time>/patterns.md                the report of the patterns
//   <time>/patterns/                  what the agents of the patterns step read and write: list-<n>.txt, notes-<n>.json,
//                                     patterns.json and verdicts.json by the agents, the other files by the script
//
// Exit 0 = success, also when no session matched. 1 = a needed file could not be read, parsed or written. 2 = a wrong
// argument, a folder that is not the newest sweep or has no prepared run, no sweep, or too few sessions for patterns.
// 3 = no transcript directory. 4 = a ruling, or a file of an agent, is missing or not valid. On 2, 3 and 4 no report and
// no history is written.
//
// Claude Code calls the line format internal (code.claude.com/docs/en/sessions), so a field that is missing reads
// `unknown` and a line that does not parse is counted.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const PLUGINS = ['dev-pipeline', 'review-toolkit', 'intake-toolkit', 'design-toolkit', 'audit-toolkit', 'second-shift'];
const OWN_SKILL = /^audit-toolkit:/;
// The first sentence of pass-1-review.md and of plain-review.md, for a blind review that has no session name.
// outsider-review.md starts as pass-1-review.md does, so its opening holds the second sentence too and is looked for first.
const BLIND_OPENINGS = {
  outsider: 'You review a proposed code change made by another engineer, before it merges. Two other sessions review it for completeness and correctness.',
  pass1: 'You review a proposed code change made by another engineer, before it merges.',
  plain: 'You are acting as a reviewer for a proposed code change made by another engineer, before it merges.',
};
const DAY = 864e5;
const PLUGIN_RE = PLUGINS.join('|');
const KEY_RE = '[A-Z][A-Z0-9_]+-\\d+';
// run.sh takes a key in any case, and writes it in lower case in the branch.
const ANY_KEY_RE = '[A-Za-z][A-Za-z0-9_]+-\\d+';

function fail(code, message) { process.stderr.write(`sweep: ${message}\n`); process.exit(code); }

// ---- masking -------------------------------------------------------------------------------------------------

// A name in this list, or one shorter than three characters, is masked only in a link or an owner/repo form, and in a
// path when a session worked in a folder with that name.
const COMMON = new Set(`accounts actions admin agent agents android anthropics api apis app apps assets auth backend base bench bin blog board bot
build cache ci claude claude-code cli client cloud code common config console core dashboard data demo dev dir docs desktop design doctor engine example examples
extension files folder frontend git github gitlab go home host infra intake internal ios java jest job jobs kit lib libs library
local log logs main mcp mobile model models module modules my-app name next node onboard org owner packages page pages pipeline platform
playground plugin private product products project projects prototype public python react release repo repos repository
review root run sandbox scripts sdk server service services shakedown shared shop site source staging starter storage store
sweep swift template templates temp test testing tests tmp tool toolkit tools tree types ui user users utils var vite vue web website
work worker workspace workspaces your-org your-repo blind blind-out checkout pass1-1 outsider-1 outsider-1-try2 outsider-2 outsider-2-try2 runs tree
archive blame branches browse commits compare contents discussions edit graphs heads history labels license merge_requests milestone
milestones network new pipelines projects pull-requests pulls raw readme readme.md refs scm security settings stargazers tags wiki wikis
about components credentials error features group issues ledger login marketplace notifications orgs search sponsors subgroup topics`.split(/\s+/));
// What this sweep writes for a name. A session that reads an earlier digest holds them.
const STAND_IN = /^(?:repo|org|ticket)-\d+$/;
const NOT_KEYS = /^(?:AC|ADR|CVE|ISO|OR|RFC|SHA|UTF)-/;
// Parts of the names that run.sh gives its sessions and folders, such as second-shift-42 and pass1-1.
const LANE_PARTS = /^(?:BUILD|REVIEW|PLAIN|PASS1?|OUTSIDER|SHIFT)-/;
// Names that say nothing about the consumer, and everyday words that make a digest hard to read when they are masked.
const PUBLIC = new Set([...PLUGINS, '.claude', '.github', 'use', 'read', 'src', 'plugins', 'skills', 'text', 'set', 'node_modules']);
const HOST_LABEL = /^(?:www|api|raw|gist|codeload|github|gitlab|bitbucket|githubusercontent|io|com|org|net|co)$/i;
const NOT_OWNERS = /^(?:about|features|login|marketplace|notifications|repos|search|settings|topics)$/i;
const GITHUB_PAGES = /^(?:codespaces|collections|contact|copilot|customer-stories|dashboard|enterprise|events|explore|issues|join|logout|new|pricing|pulls|readme|security|signup|stars|team|trending)$/i;
const NOT_CODE_HOST = /^(?:about|cli|docs|education|resources|skills|status|support)\.git(?:hub|lab)\.com$/i;

const SECRET_NAME = 'token|passw(?:or)?d|pwd|passphrase|passcode|secret|credential|(?:api|access|private|signing|encryption|client|auth)[_\\s-]?key|authorization|connection[_\\s-]?string';
const SECRET_WORD = `(?:${SECRET_NAME}|\\bpass\\b|_pass\\b)`;
// Without the bare word "pass": a question about a review pass is not about a secret.
const ASKS_SECRET = new RegExp(SECRET_NAME, 'i');
// A quoted value ends at its own closing quote, on whatever line, so that the next fields of a JSON text stay. With no
// closing quote it ends with the text. When more text is joined to the quote, or the quote is a code mark, the rest of
// the line goes too. Any other value ends with the line: where it ends inside the line is a guess, and a wrong one
// writes a secret to disk.
const quoted = (q) => String.raw`${q}(?:\\[\s\S]|[^${q}\\])*(?:${q}|\\?$)`;
const joined = (q) => String.raw`${quoted(q)}(?:(?=[\w\\"'])(?:(?:\\.|\w)*${quoted(q)})*[^\n]*)?`;
const QUOTED = '(?:\\$|@|[bfru]{1,2})?(?:' + String.raw`(?<triple>"""|'''|${'```'})[\s\S]*?(?:\k<triple>|$)|${joined('"')}|${joined("'")}`
  + String.raw`|(?<esc>\\+)(?<q>["'${'`'}])[\s\S]*?(?:(?<!\\)\k<esc>\k<q>|$)|${quoted('`')}[^\n]*)`;
const VALUE = `(?:${QUOTED}|[^\\n]+)`;
const CLOSE = '\\*{0,2}\\\\*["\'`]?\\*{0,2}';
const GIVES = `(?:${CLOSE}(?:\\s+is)?\\s*(?:=>|:=|==?|:)\\*{0,2}\\s*|${CLOSE}\\s+is\\s+)`;
const ARGUMENT = `(?:(?:bearer|basic|token|digest)\\s+)?(?:${QUOTED}|(?:\\\\\\s|\\S)+)`;
const re = (source, flags = 'gi') => new RegExp(source, flags);
// The known opening of each token shape, and what follows it.
const TOKENS = [
  ['gh[pousr]_', '[A-Za-z0-9]{16,}'], ['github_pat_', '\\w{20,}'], ['gl(?:pat|dt|rt|ptt)-', '[\\w-]{16,}'], ['sk-', '[\\w-]{16,}'], ['[sr]k_(?:live|test)_', '\\w{10,}'],
  ['whsec_', '\\w{16,}'], ['xox[a-z]-', '[\\w-]{10,}'], ['xapp-', '[\\w-]{10,}'], ['hooks\\.slack\\.com/services/', '[\\w/]+'], ['AKIA|ASIA', '[0-9A-Z]{16}'],
  ['AIza', '[\\w-]{30,}'], ['ya29\\.', '[\\w-]+'], ['npm_', '[A-Za-z0-9]{20,}'], ['pypi-', '[\\w-]{16,}'], ['hf_', '[A-Za-z0-9]{20,}'], ['figd_', '[\\w-]{16,}'],
  ['ATATT', '[\\w=-]{16,}'], ['dop_v1_', '[0-9a-f]{20,}'], ['SG\\.', '[\\w-]{16,}\\.[\\w-]{16,}'], ['eyJ', '[\\w-]{8,}\\.[\\w-]{8,}\\.[\\w-]*'],
];
// [what the masked form says, the pattern]. A first group is text that stays.
const SECRETS = [
  ['private-key', /()-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----[\s\S]*?(?:-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----|$)/g],
  ['url-password', /([a-z][a-z0-9+.-]{0,30}:\/\/)[^\s/"'<>]+(?=@)/gi],
  ['cookie', /(cookie\s*:\s*)[^\n"']+/gi],
  ['secret', re(`(${SECRET_WORD}[\\w.-]{0,60}${GIVES})${VALUE}`)],
  ['secret', re(`(--?[\\w-]{0,40}${SECRET_WORD}[\\w-]{0,40}\\s+)${ARGUMENT}`)],
  ['secret', re(`(<[\\w:-]{0,40}${SECRET_WORD}[\\w:-]{0,40}>)[^<]+`)],
  ['secret', /(\blogin\s+\S+\s+password\s+)\S+/gi],
  ['secret', /(\s(?:-u|--user)\s+)\S+:\S+/g],
  ['token', /(\bbearer\s+)[\w.~+/=-]{8,}/gi],
  ['token', /(\bbasic\s+)[\w+/=-]{16,}/gi],
  ['token', re(`()(?:${TOKENS.map(([open, rest]) => `(?:${open})${rest}`).join('|')})`, 'g')],
  ['email', /()(?<![\w.+%-])(?!git@)[\w.+%-]+@(?:[\w-]+\.)+[A-Za-z]{2,}/g],
];
const MASKED = [...new Set(SECRETS.map(([what]) => what))];
const markOf = (what) => String.fromCharCode(0xE010 + MASKED.indexOf(what));

// ---- the stricter rule that finds a secret -------------------------------------------------------------------

// Misses a value with no known shape and no secret name before it, a value with only a name that is shorter than 20
// characters or holds a space, and a password in a URL to a host name with no dot, such as `db`.
const KEY_BLOCK = /-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----(?:\s|\\[nrt]|["'+,]|\d+\t|[A-Za-z-]+: [^\n\\]*(?=[\n\\]))*[A-Za-z0-9+/=]{16}[\s\S]*?(?:-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----|$)/g;
const TOKEN_VALUE = re(`(?:(?<![A-Za-z0-9_])|(?<=\\\\[nrt]))(?:${TOKENS.map(([open, rest]) => `(${open})${rest}`).join('|')})`, 'g');
const URL_PASSWORD = /[a-z][a-z0-9+.-]{0,30}:\/\/[^\s/"'<>:@]*:([^\s/"'<>]{8,})@(\[[^\]\s]+\]|[\w.-]+)/gi;
const NAMED_VALUE = re(`(?:${SECRET_WORD}[\\w.-]{0,60}${CLOSE}\\s*(?:=>|[:=]=?)\\*{0,2}(?:\\s|\\\\[nrt]){0,80}|(?<![\\w-])--?[\\w-]{0,40}${SECRET_WORD}[\\w-]{0,40}(?:\\s|\\\\(?=\\s)){1,80}(?!-))`
  + '(?:[$@bfru]{1,2}(?=["\']))?\\\\*["\'`]{0,3}'
  + '(?:(?:bearer|basic|token|digest|apikey)\\s+)?(?=([^\\s"\'`\\\\,;&|<>(){}\\[\\]]+)([(\\[{]?))');
const PLACEHOLDER = /example|dummy|placeholder|your[-_]|change[-_]?me|redacted|sample|fake|xxxx|\.\.\.|^password$/i;
const REFERENCE = /^(?:\.{0,2}\/|~|[a-z][a-z0-9+.-]*:\/\/|[$%*{<[]|[A-Za-z_$][\w$]{0,15}(?:\??\.[A-Za-z_$]|->|::)|[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+$|\S*\/\S*\.[a-z]{1,5}$)/;
const LOCAL_HOST = /^(?:(?:.*\.)?localhost|127(?:\.\d+){3}|0\.0\.0\.0|\[::1\]|host\.docker\.internal)$/i;
// A value that is as a whole a date and time, also in a file name, in a link or in a server log.
const DATE_TIME = re('^(?:\\d{4}-?(?:0[1-9]|1[0-2])-?(?:0[1-9]|[12]\\d|3[01])|(?:0?[1-9]|[12]\\d|3[01])[/-](?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[/-]\\d{4})'
  + '(?:[T_:+-]|%20)(?:[01]\\d|2[0-3])(?:[:-]|%3A)?[0-5]\\d(?:(?:[:-]|%3A)?[0-6]\\d(?:[.-]\\d{1,9})?)?(?:Z|UTC|GMT|(?:[+-]|%2B)\\d{2}(?:(?::|%3A)?\\d{2})?)?$', 'i');
// The name of a step of the lane, with nothing before or after it. In JSON a line break before it is the letters `\n`.
const STEP_NAME = /(?<=^|[\s"'`*([{,;|>]|\\[nrt])secret[-_ ]scan(?![\w.-])/y;
const isStepName = (text, at) => { STEP_NAME.lastIndex = at; return STEP_NAME.test(text); };
const isRandom = (v) => /[A-Za-z]/.test(v) && /\d/.test(v) && new Set(v).size >= 10 && !PLACEHOLDER.test(v);
function secretsIn(text) {
  const found = []; const add = (kind, value, more) => found.push({ kind, value, name: '', open: '', ...more });
  for (const [block] of text.matchAll(KEY_BLOCK)) add('private-key', block);
  for (const m of text.matchAll(TOKEN_VALUE)) if (isRandom(m[0])) add('token', m[0], { open: m.slice(1).find(Boolean), from: m.index });
  for (const [, value, host] of text.matchAll(URL_PASSWORD)) {
    if (!LOCAL_HOST.test(host) && !/^[\w-]+$/.test(host) && !/^[$%*{[]/.test(value) && !PLACEHOLDER.test(value) && !found.some((f) => value.includes(f.value))) add('url-password', value);
  }
  for (const m of text.matchAll(NAMED_VALUE)) {
    const value = m[1].replace(/[.:*]+$/, ''); const from = m.index + m[0].length;
    const name = /[\w.-]*$/.exec(text.slice(Math.max(0, m.index - 40), m.index))[0] + /^[\w.-]+(?:\s[\w.-]+)?/.exec(m[0])[0];
    const token = found.find((f) => f.from >= from && f.from < from + value.length);
    if (token) token.name ||= name;
    else if (value.length >= 20 && !m[2] && !REFERENCE.test(value) && isRandom(value) && !DATE_TIME.test(value) && !isStepName(text, m.index)) add('secret', value, { name });
  }
  return found.filter((f, i) => found.findIndex((x) => x.value === f.value) === i);
}
// Each value that the strict rule found in this sweep, with its number. It stays in memory.
const secretValues = new Map();

const names = new Map(); // lower-case name -> { name, kind }
// Lower-case name -> what the period shows it as: org, repo and folder, a folder that a session worked in. A name that only
// the key file knows is not in it. It is null for a stored sweep that did not save it, and each name then counts as shown.
let shown = new Map();
const show = (k, as) => { if (!shown.has(k)) shown.set(k, new Set()); shown.get(k).add(as); };
// Returns the name that a stand-in is kept for, or null when the name is not masked.
function register(raw, kind, fromKeyFile = false) {
  const name = String(raw ?? '').replace(/\.git$/i, '').replace(/[.]+$/, '').replace(/-worktrees$/, '');
  const k = name.toLowerCase();
  if (!name || PUBLIC.has(k) || STAND_IN.test(name) || (kind === 'org' && /^(?:\.|\d+$)/.test(name))) return null;
  if (!names.has(k)) names.set(k, { name, kind });
  if (!fromKeyFile) show(k, kind);
  return name;
}
const isShown = (k) => !shown || shown.has(k);
const isFolderName = (k) => !shown || !!shown.get(k)?.has('folder');
const isUsedAs = (kind) => (k) => names.get(k).kind === kind || !!shown?.get(k)?.has(kind);
const isCommon = (k) => k.length < 3 || /^\d+$/.test(k) || COMMON.has(k.replace(/^\./, '').replace(/\s+/g, '-'));
const isOwn = (owner, repo) => /^manoldonev$/i.test(owner) && /^second-shift(?:\.git)?$/i.test(repo);
const owners = new Map(); // lower-case repo -> the owners that a link gives it
function registerPair(owner, repo) {
  if (isOwn(owner, repo)) return;
  owns(owner, repo); register(owner, 'org'); register(repo, 'repo');
}
function owns(owner, repo) {
  const k = String(repo ?? '').replace(/\.git$/i, '').replace(/[.]+$/, '').toLowerCase();
  if (!owners.has(k)) owners.set(k, new Set());
  owners.get(k).add(owner);
}
// The last part is the repo, and each part before it is an organization or a group.
function registerPath(parts) {
  registerPair(parts[0], parts.at(-1));
  for (const group of parts.slice(1, -1)) register(group, 'org');
}
// In a link, `/-/` or one of these words ends the path of the repo. A repo or an owner can also have such a name.
const ROUTE = /^(?:pull|issues|tree|blob|commit|actions|releases)$/i;
const ENCODED_SLASH = /%2F/i;
const API_RESOURCE = /^(?:apps|enterprises|groups|namespaces|orgs|projects|repos|repositories|teams|users|workspaces)$/;
// GitLab takes the whole path of a group or a project as one part, with `%2F` for each slash. A number is an id.
function registerApi(parts) {
  const [resource, id, next] = parts.slice(parts.findIndex((p) => API_RESOURCE.test(p)));
  if (!API_RESOURCE.test(resource) || !id || /^\d+$/.test(id)) return;
  if (/^repos/.test(resource)) { registerPair(id, next); return; }
  const path = id.split(ENCODED_SLASH);
  if (isOwn(path[0], path[1])) return;
  if (resource === 'projects' && path.length > 1) owns(path[0], path.at(-1));
  path.forEach((p, i) => register(p, resource === 'projects' && i === path.length - 1 ? 'repo' : 'org'));
}
function registerLink(host, path) {
  let parts = path.split('/');
  // A Pages site has the repo first, then its own pages.
  if (/\.git(?:hub|lab)\.io$/i.test(host)) { register(parts[0], 'repo'); return; }
  if (/^api\./i.test(host) || (parts[0] === 'api' && /^(?:v\d+|graphql)$/.test(parts[1] ?? ''))) { registerApi(parts); return; }
  parts = path.split(ENCODED_SLASH).join('/').split('/'); const [first, second] = parts;
  if (isOwn(first, second)) return;
  // A word that one host reserves can be a group on another host, or on a company's own server.
  const github = /github/i.test(host); const githubCom = /^(?:www\.)?github\.com$/i.test(host);
  if ((github && /^(?:orgs|enterprises)$/i.test(first)) || (githubCom && /^(?:apps|sponsors)$/i.test(first))
    || (/github|gitlab/i.test(host) && /^users$/i.test(first))) { register(second, 'org'); return; }
  if (githubCom && (NOT_OWNERS.test(first) || GITHUB_PAGES.test(first))) return;
  const end = parts.findIndex((p, i) => p === '-' || (i > 1 && ROUTE.test(p)));
  if (end >= 0) parts = parts.slice(0, end);
  if (github) parts = parts.slice(0, 2);
  const group = first === 'groups'; if (group) parts.shift();
  const repo = github ? 1 : parts.length - 1;
  if (repo > 0 && !group && parts[repo]) owns(parts[0], parts[repo]);
  parts.forEach((p, i) => register(p, i === 0 || i < repo || group ? 'org' : 'repo'));
}

const REPO_HINT = /github|gitlab|bitbucket|git@|atlassian\.net|repos\/|--repo|-R |nameWithOwner|browse\/|issues?\/|selectedIssue|second-shift|-toolkit:|dev-pipeline:/i;
// Both host patterns find the fixed part first and then look back. One that starts with `[\w-]+` tries a long word again
// from each of its characters.
const HOST_RE = /(?:github(?:usercontent)?|gitlab|bitbucket)(?=\.)(?<=((?:[\w-]+\.)*)(?:github(?:usercontent)?|gitlab|bitbucket))(\.[\w.-]+)(?::\d+)?\/([\w.-]+(?:(?:\/|%2F)[\w.-]+)*)/gi;
const ATLASSIAN_RE = /\.atlassian\.net(?<=([\w-]+)\.atlassian\.net)/gi;
// `-R` names a repo only for gh and glab. For cp, ls and rm a file path follows it. Between the program and `-R` no new
// command starts, but a quoted or bracketed argument can hold any character. A quote right after a word ends a text such
// as "gh pr list", and what follows is no argument.
const HERE_TEXT = String.raw`"\$\(cat <<`;
const ARGUMENTS = '(?:' + [
  String.raw`[ =]'[^']*'(?:(?:\\'|"'")'[^']*')*`,
  String.raw`[ =](?!${HERE_TEXT})"(?:\\[\s\S]|[^"\\])*"`,
  String.raw`[ =]${HERE_TEXT}(?:(?!${HERE_TEXT})[\s\S])*\n[ \t]*\)"`,
  String.raw`[ =]\\"[^"]*"`, // a command inside a JSON text
  String.raw`\([^()]*\)|\\['\n]|[^\n;|&'"${'`'}()]`,
].join('|') + ')*';
const REPO_PATH = String.raw`\\?["']?([\w.-]+(?:\/[\w.-]+)+)`;
const REPO_FLAG = re(`--repo[ =]${REPO_PATH}`, 'g');
const REPO_OPTION = re(String.raw`\s-R (?<=(?<![\w.-])(?:gh|glab)(?=\s)${ARGUMENTS})${REPO_PATH}`, 'g');
// Each of them ends with the path of a repo, which is its one group.
const REPO_FORMS = [/git@[\w.-]+:(?:\d+\/)?([\w.-]+(?:\/[\w.-]+)+)/g, /(?:repos\/|"nameWithOwner":\s*")([\w.-]+\/[\w.-]+)/g, REPO_FLAG, REPO_OPTION];
function collectNames(text, keys) {
  if (!REPO_HINT.test(text)) return;
  for (const [link, left, right, path] of text.matchAll(HOST_RE)) {
    const host = left + link.slice(0, link.indexOf(right) + right.length);
    if (NOT_CODE_HOST.test(host)) continue;
    for (const label of (left + right).split('.')) if (!HOST_LABEL.test(label)) register(label, 'org');
    registerLink(host, path);
  }
  for (const form of REPO_FORMS) for (const [, p] of text.matchAll(form)) registerPath(p.split('/'));
  for (const [, org] of text.matchAll(ATLASSIAN_RE)) register(org, 'org');
  for (const [, key] of text.matchAll(re(`(?:/browse/|/issues?/|selectedIssue=)(${ANY_KEY_RE})\\b`, 'g'))) if (!STAND_IN.test(key)) keys.add(key.toUpperCase());
  for (const [, skill, args] of text.matchAll(GIVEN_INLINE)) for (const k of keysGiven(skill, args)) keys.add(k);
}
const keysLike = (text, shape) => (String(text).match(new RegExp(`(?<![A-Za-z0-9])${shape}(?![A-Za-z0-9])`, 'g')) ?? []).filter((k) => !STAND_IN.test(k)).map((k) => k.toUpperCase()).filter((k) => !NOT_KEYS.test(k));
const keysIn = (text) => keysLike(text, KEY_RE);
// For a branch, a folder and a session name, where a key in lower case counts too.
const keysNamed = (text) => [...keysIn(text), ...keysLike(text, ANY_KEY_RE).filter((k) => !LANE_PARTS.test(k))];
const OURS = new RegExp(`^(?:${PLUGIN_RE}):[\\w-]+$`);
// A slash command, its argument tag and a Skill call all take their keys from here. The argument of another command,
// such as a model name, is no key only because it looks like one in lower case.
const keysGiven = (skill, args) => (OURS.test(skill ?? '') ? keysNamed(args) : keysIn(args));
// In a text the argument is the rest of the line. Which word in it is the ticket is a guess, so none is made: the value
// of a flag is masked too.
const GIVEN_INLINE = re(`/((?:${PLUGIN_RE}):[\\w-]+)([^\\n]*)`, 'g');
// Not a part of a version, nor the end of a word such as `app-42`, which the rules for names read.
const BARE_NUMBER = /(?<![\w\uE000]|[A-Za-z_]-|\d\.)\d+(?!\w|\.\d)/g;

const TEMP_ROOTS = [...new Set(['/tmp', '/private/tmp', '/var/tmp', '/var/folders', '/private/var/folders', os.tmpdir()])].filter((d) => d !== '/');
const inTemp = (cwd) => TEMP_ROOTS.some((d) => cwd === d || cwd.startsWith(d.replace(/\/$/, '') + '/'));

// The folder's own name is the repo, whatever else is above it. A worktree folder names its repo instead.
function repoOf(cwd) {
  if (inTemp(cwd)) return null;
  const parts = cwd.replace(/^\/(?:Users|home)\/[^/]+/, '').split('/').filter(Boolean);
  const own = parts.indexOf('.claude'); if (own >= 0) parts.length = own;
  let at = parts.findIndex((p) => p.endsWith('-worktrees'));
  if (at < 0) at = parts.length - 1;
  if (at < 0) return null;
  for (const above of parts.slice(0, at)) if (!isCommon(above.toLowerCase())) register(above, 'org');
  const repo = register(parts[at], 'repo'); if (repo) show(repo.toLowerCase(), 'folder');
  return repo ?? parts[at].replace(/-worktrees$/, '');
}

class StandIns {
  constructor(file) {
    this.file = file; this.byStandIn = {}; this.byName = new Map(); this.count = { repo: 0, org: 0, ticket: 0 };
    let text;
    try { text = fs.readFileSync(file, 'utf8'); } catch (e) { if (e.code === 'ENOENT') return; throw e; }
    let stored;
    try { stored = JSON.parse(text); } catch { fail(1, `the key file does not parse, and a new one would change every stand-in: ${file}`); }
    for (const [standIn, name] of Object.entries(stored)) {
      const [, kind, n] = /^(repo|org|ticket)-(\d+)$/.exec(standIn) ?? [];
      if (!kind || typeof name !== 'string') fail(1, `the key file has an entry that the sweep did not write (${standIn}): ${file}`);
      this.byStandIn[standIn] = name; this.byName.set(name.toLowerCase(), standIn);
      this.count[kind] = Math.max(this.count[kind], Number(n));
      if (kind !== 'ticket') register(name, kind, true);
    }
  }
  // What the period shows of each name, with the stand-in in the place of the name, for the steps that read no transcript.
  get shown() { return Object.fromEntries([...shown].filter(([k]) => this.byName.has(k)).map(([k, as]) => [this.byName.get(k), [...as]])); }
  useShown(stored) {
    shown = stored ? new Map(Object.entries(stored).filter(([standIn]) => this.byStandIn[standIn]).map(([standIn, as]) => [this.byStandIn[standIn].toLowerCase(), new Set(as)])) : null;
  }
  get(name, kind) {
    const k = name.toLowerCase();
    if (!this.byName.has(k)) {
      const standIn = `${kind}-${++this.count[kind]}`;
      this.byName.set(k, standIn); this.byStandIn[standIn] = name;
    }
    return this.byName.get(k);
  }
  get ticketKeys() { return Object.entries(this.byStandIn).filter(([s, name]) => s.startsWith('ticket-') && !name.startsWith('#')).map(([, name]) => name); }
  ticket(n) { return this.get(/^\d+$/.test(n) ? `#${n}` : n, 'ticket'); }
  save() { replaceFile(this.file, JSON.stringify(this.byStandIn, null, 2) + '\n'); }
}
// A sweep that stops halfway leaves the old file whole.
function replaceFile(file, text) {
  const tmp = `${file}.tmp`;
  fs.writeFileSync(tmp, text, { mode: 0o600 });
  fs.renameSync(tmp, file);
}

const quote = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// A space in a folder name is `\ ` in a shell, `%20` in a link and often `-` in a branch.
const SPACE = '(?:\\\\*\\s|%20|-)+';
const flat = (s) => s.toUpperCase().replace(re(SPACE), '-');
const oneOf = (list) => list.sort((a, b) => b.length - a.length).map((s) => quote(s).replace(/\s+/g, SPACE)).join('|');
// Claude Code names a transcript folder after the whole working folder, with `-` for each character that is no letter a-z
// and no digit. Where a name in it starts and ends is lost, so all of it is masked. It also stands in the path of a
// session's scratch folder, and alone in a folder listing.
const TRANSCRIPT_FOLDER = /(?:(?<=(?<![\w-])(?:projects|claude-\d+)[/\\]+)(?:-|[A-Za-z]--)|-Users-|(?<![\w-])-home-[A-Za-z0-9]+-)[^/\\\s"'`]*/g;

// A link of a file is a local path. A link to a code host often has no scheme.
const LINK = /(?:\b(?!file:)[a-z][a-z0-9+.-]{0,30}:\/\/|(?:github(?:usercontent)?|gitlab|bitbucket)\.[\w.-]+(?::\d+)?\/)[^\s"'`<>|\\)\]]*/gi;
// Finds a name that is a whole part of a path, also with a ticket number after it.
// `/app:x` can be a slash command. With a folder before it, as in `code/app:x`, it is a path.
const pathRe = (list, before) => list && new RegExp(`(?:(?<=[${before}]|%2F)(${list})(?:-(\\d+)(?![A-Za-z0-9]|\\.\\d)|(?=-\\d+\\.\\d)|(?![\\w-]|[:.]\\w))|(?<=[\\w.~\\u0080-\\uFFFF-]/)(${list})(?=:)|(?<![\\w.-])(${list})(?=/|%2F)|(?<![A-Za-z0-9])(${list})(?=-worktrees|\\.git\\b))`, 'gi');
// The rest of one path part, up to the next slash. A space in it has a backslash.
const IN_PART = '(?:\\\\ |[^\\s/"\'`<>|()\\[\\]])*';

// A masker for one session: `hay` is all of the session's text, so that only the names in it are searched for.
function masker(standIns, hay, known, branches) {
  const low = hay.toLowerCase();
  const keys = new Set([...known].filter((k) => low.includes(k.toLowerCase())));
  const here = [...names.keys()].filter((k) => /\s/.test(k) || low.includes(JSON.stringify(k).slice(1, -1)));
  const byFlat = new Map(here.map((k) => [flat(k), names.get(k)]));
  const plain = oneOf(here.filter((k) => !isCommon(k) && isShown(k))); const old = oneOf(here.filter((k) => !isCommon(k) && !isShown(k)));
  const orgs = oneOf(here.filter(isUsedAs('org'))); const repos = oneOf(here.filter(isUsedAs('repo')));
  const stand = (k) => { const e = names.get(k.toLowerCase()) ?? byFlat.get(flat(k)); return standIns.get(e.name, e.kind); };
  // `shop-88` in `acme-shop-88` can be the end of a repo name, so a key after a dash waits until the names are masked.
  const keyRe = keys.size && new RegExp(`(?<![A-Za-z0-9-])(?:${oneOf([...keys])})(?![A-Za-z0-9])`, 'gi');
  const dashedKeyRe = keys.size && new RegExp(`(?<=-)(?:${oneOf([...keys])})(?![A-Za-z0-9])`, 'gi');
  const secrets = [...secretValues.keys()].filter((v) => hay.includes(v) || hay.includes(JSON.stringify(v).slice(1, -1))).sort((a, b) => b.length - a.length);
  const numbered = branches.filter((b) => /\d/.test(b)); const branchRe = numbered.length && new RegExp(`(?<![\\w.-])(?:${oneOf(numbered)})(?![\\w-])`, 'g');
  const TICKET = '(?:-(\\d+)(?![A-Za-z0-9]|\\.\\d))?';
  const wordRe = (list, where = '') => list && new RegExp(`(?:(?<![A-Za-z0-9])|(?<=%2F))(${list})(?![A-Za-z0-9])${TICKET}${where}`, 'gi');
  const plainRe = wordRe(plain);
  // A name that only the key file knows, as a piece of a word that holds a slash. The names of the period are in the list
  // too, so that the longest name wins.
  const pieceRe = old && wordRe(oneOf(here.filter((k) => !isCommon(k))), `(?:(?<=(?:/|%2F)${IN_PART}\\1(?:-\\d+)?)|(?=${IN_PART}(?:/|%2F)))`);
  // Each list has the names that are masked everywhere too, so that the longest name wins in a path.
  const linkRe = pathRe(oneOf([...here]), '/~='); const localRe = pathRe(oneOf(here.filter((k) => !isCommon(k) || isFolderName(k))), '/~');
  const pairRe = orgs && repos && new RegExp(`(?<![\\w.-])(?:${orgs})(?:(?:/|%2F)(?:${orgs}))*(?:/|%2F)(?:${repos})(?:-\\d+(?!\\w))?(?:(?=-\\d+\\.\\d|\\.git\\b)|(?![\\w-]|\\.\\w))`, 'gi');
  return (text) => {
    // A masked piece leaves as a private-use token, so that no later rule reads a stand-in as text.
    const held = []; const hold = (s) => `\uE000${held.push(s) - 1}\uE001`;
    const ticket = (n) => hold(standIns.ticket(n));
    const maskKeys = (s, pattern = keyRe) => (pattern ? s.replace(pattern, (k) => ticket(k.toUpperCase())) : s);
    const named = (m, k, n) => hold(stand(k)) + (n ? `-${ticket(n)}` : '');
    const parts = (s, pattern) => (pattern ? s.replace(pattern, (m, a, n, b, c, d) => named(m, a ?? b ?? c ?? d, n)) : s);
    const maskNames = (s) => {
      if (linkRe) {
        s = s.replace(LINK, (m) => parts(m, linkRe));
        for (const form of REPO_FORMS) s = s.replace(form, (m, p) => m.slice(0, m.length - p.length) + parts(p, linkRe));
      }
      if (pairRe) s = s.replace(pairRe, (m) => parts(m, linkRe));
      s = parts(s, localRe);
      if (pieceRe) s = s.replace(pieceRe, named);
      if (plainRe) s = s.replace(plainRe, named);
      return maskKeys(s, dashedKeyRe);
    };
    let s = text.replace(/[\uE000-\uE01F]/g, '').replace(/manoldonev\/second-shift(?![\w-])/gi, (m) => hold(m))
      .replace(/^[ \t]*PASS(?=:)/gm, (m) => hold(m)); // a test result, not a password
    // Each masked character becomes one mark, so that a place in `s` stays a place in `before`. A pattern can cover only a
    // part of a found value, and the marks of the value cover the rest.
    const before = s;
    for (const [what, pattern] of SECRETS) s = s.replace(pattern, (m, keep) => keep + markOf(what).repeat(m.length - keep.length));
    for (const v of secrets) {
      const mark = markOf(secretValues.get(v).kind);
      for (let at = before.indexOf(v); at >= 0; at = before.indexOf(v, at + v.length)) {
        s = s.slice(0, at) + s.slice(at, at + v.length).replace(/[^\uE010-\uE01F]/g, mark) + s.slice(at + v.length);
      }
    }
    s = s.replace(/([\uE010-\uE01F])\1*/g, (m, mark) => hold(`[masked ${MASKED[mark.charCodeAt(0) - 0xE010]}]`)).replace(TRANSCRIPT_FOLDER, () => hold('[folder]')).replace(/\/(?:Users|home)\/[^/\s"'`:]+/g, '~');
    if (branchRe) s = s.replace(branchRe, (b) => maskNames(maskKeys(b)).replace(/(^|[/_-])(\d+)(?=$|[/_-])/g, (m, sep, n) => sep + ticket(n)));
    s = maskKeys(s)
      .replace(GIVEN_INLINE, (m, skill, args) => `/${skill}${args.replace(BARE_NUMBER, ticket)}`)
      .replace(/(?<!&)#(\d{1,7})(?![A-Za-z0-9_])/g, (m, n) => `#${ticket(n)}`)
      .replace(/(\/(?:issues?|pulls?|merge_requests|discussions)\/)(\d+)/g, (m, p, n) => p + ticket(n))
      .replace(/(worktrees[/-]|pipeline-state\/(?:run-)?|second-shift-)(\d+)(?!\d|\.\d)/g, (m, p, n) => p + ticket(n))
      .replace(/(?<!\w)(\d+)(?=-(?:build|review|plain|pass1|outsider)-)/g, (m, n) => ticket(n));
    return maskNames(s).replace(/\uE000(\d+)\uE001/g, (m, i) => held[i]);
  };
}

// ---- reading one session -------------------------------------------------------------------------------------

function* linesOf(file) {
  const buf = fs.readFileSync(file);
  for (let from = 0, n = 1; from < buf.length; n++) {
    let to = buf.indexOf(10, from); if (to < 0) to = buf.length;
    // macOS can give an accented folder name in another Unicode form than the text that names it.
    const line = buf.toString('utf8', from, to).trim().normalize('NFC'); from = to + 1;
    if (line) yield [n, line];
  }
}
function eachString(v, fn) {
  if (typeof v === 'string') fn(v);
  else if (v && typeof v === 'object') for (const x of Object.values(v)) eachString(x, fn);
}
const textOf = (content) => (typeof content === 'string' ? content
  : Array.isArray(content) ? content.filter((b) => b?.type === 'text' && !isNoise(b.text ?? '')).map((b) => b.text).join('\n') : '');
// What Claude Code adds in the operator's place: command output, reminders, notices of finished tasks.
const isNoise = (t) => /^\s*<(?:local-command-|bash-std|task-notification|system-reminder|teammate-message|ide_)/.test(t);
// How a queued message of a subagent or of another session starts. Its line has no field that says who sent it.
const FROM_OTHERS = /^\s*(?:<agent-message|<cross-session-message|\[Cross-session)/;
const COMMAND = /^\s*<command-(?:message|name|args)>/;
function commandOf(t) {
  if (!COMMAND.test(t)) return null;
  const name = /<command-name>\s*\/?([^<]*?)\s*<\/command-name>/.exec(t)?.[1]; if (!name) return null;
  const args = /<command-args>([\s\S]*?)<\/command-args>/.exec(t)?.[1].trim() ?? '';
  return { name, args, text: `/${name}${args ? ' ' + args : ''}` };
}

const SUBCOMMANDS = /^(?:aws|brew|bun|cargo|claude|docker|dotnet|gcloud|gh|git|go|gradle|gradlew|helm|kubectl|make|mvn|mvnw|npm|npx|pip3?|pnpm|poetry|systemctl|terraform|uv|yarn)$/;
const TAKES_VALUE = /^(?:-C|-c|-R|-f|-n|--repo|--cwd|--prefix|--git-dir|--work-tree|--context|--namespace)$/;
const HERE_DOC = /(?<!<)(?<op><<-?[ \t]*(?<quote>\\|['"]|)(?<tag>[\w.-]+)['"]?)(?<rest>[^\n]*)\n(?<body>(?:[\s\S]*?\n)??)[ \t]*\k<tag>(?=\n|$)/g;
const BEFORE_COMMAND = /^(?:[A-Za-z_]\w*=.*|if|elif|while|until|time|do|then|else|[!{])$/;
const PROGRAM = /^[A-Za-z./][\w./-]*$/;
const NO_WORK = /^(?:cd|echo|printf|export|set|mkdir|true|test|read|for|in|done|case|esac|fi|select|function)$/;
const OFTEN_DENIED = /^(?:rm|git (?:merge|reset|rebase|clean|branch|stash|checkout|restore|push))(?=-|$)/;
const WRAPPER = /^(?:sudo|exec|nohup|env|nice|xargs|timeout)$/;
// The options of a wrapper that take the next word as their value.
const WRAPPER_VALUE = {
  sudo: /^(?:-[CDgpRTu]|--user|--group)$/, env: /^(?:-[uC]|--unset|--chdir)$/, xargs: /^-[adEIJLnPRs]$/, nice: /^-n$/,
  timeout: /^(?:-[ks]|--signal|--kill-after)$/, exec: /^-a$/,
};

// The simple commands of a call, each with its words, the place of each word, and whether it runs inside a quoted text. A
// quoted text is the word `""` and a substitution is `$()`. The words of an array, of arithmetic, of a glob and of a
// pattern in `[[ ]]` or `case` are no command. Misses a substitution in the body of a here-document, and a `case` inside
// `$(...)`, which ends at its first `)`.
function simpleCommands(command) {
  const text = command.replace(HERE_DOC, ' $<rest>'); const all = []; let i = 0;
  const skip = (pattern) => { pattern.lastIndex = i; i += pattern.exec(text)[0].length; };
  const substitution = (c, quoted) => {
    if (c === '`') read('`', quoted, true);
    else if (c === '$' && text[i] === '(') { i++; read(')', quoted, text[i] !== '('); } else return false;
    return true;
  };
  const string = () => {
    while (i < text.length) { const c = text[i++]; if (c === '"') return; if (c === '\\') i++; else substitution(c, true); }
  };
  function read(end, quoted, runs) {
    const own = []; let piece; let word;
    const open = (by) => { piece = { words: [], quoted, runs, by }; word = null; own.push(piece); all.push(piece); };
    const add = (part) => { if (!word) piece.words.push(word = { text: '', at: i }); word.text += part; };
    const holds = (t) => piece.words.some((w) => w.text === t);
    const inTest = () => holds('[[') && !holds(']]');
    open();
    while (i < text.length) {
      const c = text[i++];
      if (c === end) return;
      if (c === '\\') { if (text[i] !== '\n') add(c + (text[i] ?? '')); i++; }
      else if (c === "'") { skip(word?.text.endsWith('$') ? /(?:\\[\s\S]|[^'\\])*'?/y : /[^']*'?/y); add('""'); }
      else if (c === '"') { string(); add('""'); }
      else if (substitution(c, quoted)) add('$()');
      else if (c === '#' && !word) skip(/[^\n]*/y);
      else if (c === '(' && text[i] === ')') { i++; piece.words = []; word = null; } // the name of a function
      else if (c === '(' && (!runs || inTest() || (word && !/[<>]$/.test(word.text)))) { read(')', quoted, false); add('()'); }
      else if (c === '(') { read(')', quoted, text[i] !== '('); open(); }
      else if (c === ')') {
        for (const p of [...own].reverse()) { if (p.words.some((w) => w.text === 'in')) break; p.runs = false; if (p.by !== '|') break; }
        open(c);
      }
      else if (/[;&|\n]/.test(c) && !inTest() && !(/[&|]/.test(c) && (/[<>]/.test(text[i - 2] ?? '') || (c === '&' && text[i] === '>')))) open(c);
      else if (/\s/.test(c)) word = null;
      else add(c);
    }
  }
  read(undefined, false, true);
  return all.filter((p) => p.runs);
}
function nameOf(words) {
  const [first = '', ...rest] = words.map((w) => w.text); const program = path.basename(first);
  if (!PROGRAM.test(first) || !program || NO_WORK.test(program)) return null;
  let sub = '';
  if (SUBCOMMANDS.test(program)) {
    for (let w = 0; w < rest.length; w++) {
      if (TAKES_VALUE.test(rest[w])) w++;
      else if (!rest[w].startsWith('-')) { if (/^[\w:.@/-]+$/.test(rest[w])) sub = ' ' + rest[w]; break; }
    }
  }
  return program + sub;
}
// The words of a command from its program on. With `unwrap` a wrapper and its options go too.
function programOf(words, unwrap) {
  const left = [...words];
  while (left.length) {
    const wrapper = path.basename(left[0].text);
    if (BEFORE_COMMAND.test(left[0].text)) left.shift();
    else if (unwrap && WRAPPER.test(wrapper)) {
      left.shift();
      while (/^-|^[\d.]+[smhd]?$/.test(left[0]?.text ?? '')) if (WRAPPER_VALUE[wrapper]?.test(left.shift().text)) left.shift();
    } else break;
  }
  return left;
}
// Claude Code does not say which part of a command it refused, so the group is a guess by a small closed rule and not by
// a shell parser: a form that the rule does not name can get another group, and the example shows the whole command.
function shapeOf(tool, input, reason) {
  if (tool !== 'Bash' || typeof input?.command !== 'string') return tool;
  const commands = simpleCommands(input.command);
  const inOrder = (unwrap) => commands.map(({ words, quoted }) => ({ words: programOf(words, unwrap), quoted })).filter((c) => c.words.length)
    .map(({ words, quoted }) => ({ name: nameOf(words), at: words[0].at, quoted })).sort((a, b) => a.at - b.at);
  if (reason.startsWith('rule:')) for (const { name } of inOrder(true)) { const [denied] = OFTEN_DENIED.exec(name ?? '') ?? []; if (denied) return denied; }
  const all = inOrder(false); const outside = all.find((c) => !c.quoted)?.at ?? Infinity;
  const named = all.filter((c) => c.name);
  return (named.find((c) => !c.quoted || c.at < outside) ?? named[0])?.name ?? 'other';
}
// In JSON a line break is `\n`, and that letter would hide the start of the next word from the masking. So each control
// character is written as itself.
const jsonOf = (input) => JSON.stringify(input).replace(/\\(?:u[\da-f]{4}|[\s\S])/g, (m) => (/["\\]$/.test(m) ? m : JSON.parse(`"${m}"`)));
const callText = (tool, input) => `${tool}: ${typeof input?.command === 'string' ? input.command : jsonOf(input ?? {})}`;

// A refused call is the operator's own no, or a denial by a rule, a hook or auto mode. The `source` values are those of
// the tool_decision event (code.claude.com/docs/en/monitoring-usage): user_* is a person, config and hook are not.
function refusalOf(o) {
  const decision = o.permissionDecision; const kind = o.toolDenialKind;
  if (!kind && (!decision?.decision || decision.decision === 'accept')) return null;
  const byOperator = decision?.source ? /^user/.test(decision.source) : /reject|abort|interrupt|cancel/i.test(kind ?? '');
  return { byOperator: byOperator || decision?.decision === 'cancelled', reason: decision?.reasonCode || kind || 'unknown' };
}

const SPAWNED = new RegExp(`^(\\d+|${ANY_KEY_RE})-(build|review|plain|pass1|outsider)-[A-Za-z0-9-]+$`);
// replay.py gives each run the folder <out>/runs/<case>-<arm>-<number>, and every session of the run works in or below it.
const REPLAYED = /\/runs\/[^/]+-[^/]+-\d+(?:\/|$)/;
const VERSION_PATH = re(`second-shift/(${PLUGIN_RE})/(\\d+\\.\\d+\\.\\d+)(?=/)`, 'g');

function readSession(id, main, agentFiles, unreadable) {
  const s = {
    id, name: null, cwd: null, branch: null, branches: [], keys: new Set(), claude: null, from: null, to: null, skills: [], based: {}, seen: {},
    turns: new Set(), tools: {}, agents: [], said: [], interrupts: [], errors: [], denials: [], first: null, final: null, broken: 0, read: 0,
    calls: [], texts: [], spoken: [], hits: [], writes: [], ours: [], repos: [],
  };
  const queued = []; let afterNo = false; let did = 'none'; // the last message or call of the main file
  const folders = new Map(); // each working folder -> whether a line in it names a git branch
  let now = { time: 0, seq: 0, agent: null }; let seq = 0; // the place of the line
  let running = null; const starts = []; // the last skill of the file that is read, and each skill of the main file
  const addSkill = (skill, how, agent) => { if (OURS.test(skill ?? '')) { s.skills.push({ skill, how }); running = { skill, ...now }; if (!agent) starts.push(running); } };
  const say = (at, kind, text) => {
    const t = text.trim(); if (!t) return;
    const i = queued.indexOf(t);
    if (i >= 0) { queued.splice(i, 1); return; }
    s.said.push({ at, kind, text: t, did, ...now });
  };
  const enqueue = (at, content) => {
    const t = (typeof content === 'string' ? content : textOf(content)).trim();
    if (!t || isNoise(t)) return;
    if (!FROM_OTHERS.test(t)) s.said.push({ at, kind: 'queued', text: t, did, ...now });
    queued.push(t);
  };
  // A headless session can queue the prompt of its script first.
  const unsay = (text) => {
    const i = queued.indexOf(text.trim()); if (i < 0) return;
    const [t] = queued.splice(i, 1);
    const at = s.said.findLastIndex((x) => x.kind === 'queued' && x.text === t);
    if (at >= 0) s.said.splice(at, 1);
  };

  const readFile = (file, agent) => {
    const calls = new Map(); const uuids = new Set(); const turns = agent ? new Set() : s.turns;
    let waiting = []; // denials with no later text or call yet
    let folder = null; now = { time: 0, seq, agent }; running = null;
    // A subagent that started no skill works for the one that the main file ran at that time.
    const startNow = () => running ?? (agent ? starts.findLast((x) => x.time <= now.time) : null);
    for (const [n, line] of linesOf(file)) {
      const at = `${id}${agent ? ` agent ${agent}` : ''} line ${n}`;
      let o; try { o = JSON.parse(line); } catch { o = null; }
      if (!o || typeof o !== 'object') { s.broken++; continue; }
      // A resumed session can hold its earlier lines twice.
      if (o.uuid) { if (uuids.has(o.uuid)) continue; uuids.add(o.uuid); }
      const time = Date.parse(o.timestamp ?? '');
      if (time) { if (!s.from || time < s.from) s.from = time; if (!s.to || time > s.to) s.to = time; }
      now = { time: time || now.time, seq: ++seq, agent }; // a line with no time stands where the line before it stands
      eachString(o, (t) => {
        collectNames(t, s.keys);
        if (t.includes('second-shift/')) {
          const target = t.startsWith('Base directory for this skill:') ? s.based : s.seen;
          for (const [, p, v] of t.matchAll(VERSION_PATH)) (target[p] ??= new Set()).add(v);
        }
      });
      if (typeof o.prRepository === 'string' && o.prRepository.includes('/')) registerPair(...o.prRepository.split('/'));
      const branch = typeof o.gitBranch === 'string' && o.gitBranch !== 'HEAD' ? o.gitBranch : '';
      if (branch && !s.branches.includes(branch)) { s.branches.push(branch); for (const k of keysNamed(branch)) s.keys.add(k); }
      if (typeof o.cwd === 'string') {
        if (!folders.has(o.cwd)) for (const k of keysNamed(o.cwd)) s.keys.add(k);
        folders.set(o.cwd, folders.get(o.cwd) || !!branch); folder = o.cwd;
      }
      const byScript = o.promptSource === 'sdk' || o.promptSource === 'system';
      if (!agent) {
        s.name = o.customTitle ?? o.agentName ?? s.name;
        if (typeof o.cwd === 'string') s.cwd ??= o.cwd;
        s.branch ??= branch || null;
        s.claude ??= o.version ?? null;
        if (o.type === 'queue-operation' && o.operation === 'enqueue') enqueue(at, o.content);
        const a = o.attachment;
        if (a?.type === 'queued_command' && a.commandMode !== 'task-notification' && (a.origin?.kind ?? 'human') === 'human') {
          const t = typeof a.prompt === 'string' ? a.prompt : textOf(a.prompt);
          if (byScript) unsay(t); else if (!isNoise(t) && !FROM_OTHERS.test(t)) say(at, 'queued', t);
        }
      }
      const content = o.message?.content;
      const message = o.type === 'assistant' || o.type === 'user' ? content : o.type === 'queue-operation' ? o.content
        : o.attachment?.type === 'queued_command' ? o.attachment.prompt : null;
      const words = typeof message === 'string' ? message : Array.isArray(message) ? message.filter((b) => b?.type === 'text').map((b) => b.text).join('\n') : '';
      if (words) s.texts.push({ at, time: now.time, text: words, call: null });
      if (o.type === 'assistant') {
        afterNo = false;
        if (o.message?.model !== '<synthetic>') turns.add(o.message?.id ?? o.uuid ?? n);
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type === 'tool_use') {
            const call = { name: String(b.name), input: b.input, message: o.message.id, at, ...now, cwd: folder ?? '/', start: startNow(), state: 'no result' };
            calls.set(b.id, call); s.calls.push(call); s.tools[b.name] = (s.tools[b.name] ?? 0) + 1;
            if (b.name === 'Skill') {
              addSkill(b.input?.skill, 'Skill call', agent);
              for (const k of keysGiven(b.input?.skill, b.input?.args ?? '')) s.keys.add(k);
            }
          }
        }
        const t = textOf(content).trim(); if (t && !agent && !o.isSidechain) { s.final = t; s.spoken.push({ at, ...now, text: t }); }
        const called = Array.isArray(content) && content.find((b) => b?.type === 'tool_use');
        const next = t || (called && callText(called.name, called.input));
        if (next && !agent) did = next;
        // One message can make more calls at once, and its later calls do not answer the refusal of the first.
        if (next) waiting = waiting.filter((w) => (w.message && w.message === o.message?.id) || (w.denial.next = next, false));
      } else if (o.type === 'user') {
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type !== 'tool_result') continue;
          const call = calls.get(b.tool_use_id); const tool = call?.name ?? 'unknown';
          const text = typeof b.content === 'string' ? b.content : (b.content ?? []).map((x) => x?.text ?? '').join('\n');
          const no = refusalOf(o);
          if (call) { call.state = no ? 'refused' : b.is_error === true ? 'failed' : 'ran'; call.end = now; }
          s.texts.push({ at, ...now, text, call: call ?? { name: tool, state: 'unknown' } });
          if (no?.byOperator) { s.interrupts.push({ at, text }); afterNo = true; }
          else if (no) {
            const denial = { at, time, tool, shape: shapeOf(tool, call?.input, no.reason), reason: no.reason, text, call: callText(tool, call?.input), next: '' };
            s.denials.push(denial); waiting.push({ denial, message: call?.message });
          }
          else if (b.is_error === true) s.errors.push({ at, tool, text });
          // The shape is AskUserQuestionOutput (code.claude.com/docs/en/agent-sdk/typescript). `afkTimeoutMs` marks a
          // dialog that closed by itself, so nobody answered it.
          const r = o.toolUseResult;
          if (tool === 'AskUserQuestion' && !agent && r && typeof r === 'object' && r.afkTimeoutMs == null) {
            const asked = [].concat(call.input?.questions ?? []);
            const secret = (question) => ASKS_SECRET.test(question) || asked.some((q) => q?.question === question && ASKS_SECRET.test(q.header ?? ''));
            for (const [question, answer] of Object.entries(r.answers ?? {})) say(at, 'answer', `${question} → ${secret(question) ? '[masked secret]' : [].concat(answer).join(', ')}`);
            if (typeof r.response === 'string') say(at, 'answer', asked.some((q) => secret(q?.question ?? '')) ? '[masked secret]' : r.response);
          }
        }
        if (agent || o.isSidechain || o.isMeta || o.isCompactSummary || (o.origin?.kind ?? 'human') !== 'human') continue;
        const t = textOf(content); if (!t.trim() || isNoise(t)) continue;
        if (t.trimStart().startsWith('[Request interrupted by user')) {
          if (!afterNo) s.interrupts.push({ at, text: t.trim() });
          afterNo = false; continue;
        }
        afterNo = false;
        const command = commandOf(t);
        if (command) { addSkill(command.name, 'slash command'); for (const k of keysGiven(command.name, command.args)) s.keys.add(k); }
        s.first ??= { at, ...now, time, text: command?.text ?? t };
        if (byScript) unsay(command?.text ?? t); else say(at, command ? 'command' : 'typed', command?.text ?? t);
      }
    }
    s.read++;
    if (agent) s.agents.push({ agent, turns: turns.size });
  };

  for (const [file, agent] of [[main, null], ...agentFiles]) {
    try { readFile(file, agent); } catch { unreadable.push(`${id}${agent ? ` agent ${agent}` : ''}`); }
  }
  // Whether a queued text was typed by the operator is known only when the whole file is read. Nobody types to a subagent, so
  // a skill that it started itself goes on.
  const requests = s.said.filter((x) => x.kind !== 'answer' && !(x.text.startsWith('/') && OURS.test(x.text.slice(1).split(/\s/)[0])));
  for (const call of s.calls) {
    const { start } = call; const ended = start && !start.agent && requests.some((x) => x.seq > start.seq && precedes(x, call));
    call.skill = !start ? 'no skill yet' : ended ? `after ${start.skill}` : start.skill;
  }
  if (s.name) for (const k of keysNamed(s.name)) s.keys.add(k);
  s.repo = s.cwd ? repoOf(s.cwd) : null;
  // A folder below one with a git branch is a part of that repo, and its name is an ordinary word.
  const roots = [...folders].filter(([, git]) => git).map(([dir]) => dir + '/');
  for (const [dir, git] of folders) if (!roots.some((root) => dir.startsWith(root))) { const repo = repoOf(dir); if (git && repo) s.repos.push(repo); }
  s.folders = [...folders.keys()];
  const [, ticket, spawned] = SPAWNED.exec(s.name ?? '') ?? []; s.ticket = ticket;
  const opening = Object.keys(BLIND_OPENINGS).find((k) => s.first?.text.trimStart().startsWith(BLIND_OPENINGS[k]));
  s.blind = ['plain', 'pass1', 'outsider'].includes(spawned) || !!opening;
  s.started = spawned ? { how: 'spawned', what: spawned } : s.skills.length ? { how: s.skills[0].how, what: s.skills[0].skill }
    : opening ? { how: 'blind prompt', what: opening } : null;
  // Nobody typed the prompt of a session that a script started. A headless session can also queue it first.
  if ((spawned || opening) && s.first) {
    const i = s.said.findIndex((x) => x.at === s.first.at || x.text === s.first.text.trim());
    if (i >= 0) s.said.splice(i, 1);
  }
  s.benchmark = /^bench-/.test(s.name ?? '') || REPLAYED.test(s.cwd ?? '') || (!!s.cwd && inTemp(s.cwd)
    && !new RegExp(`/(?:second-shift-(?:\\d+|${ANY_KEY_RE})-[^/]*|plain-review-[0-9a-f]+(?:-pass-1|-outsider)?)(?:/|$)`).test(s.cwd));
  s.records = s.blind ? recordFiles(s.first?.text ?? '') : [];
  return s;
}

// The words "decision record" are in every blind prompt, so only a file header of the diff counts.
function recordFiles(prompt) {
  const all = prompt.split('\n'); const from = all.indexOf('<diff>');
  let to = from < 0 ? -1 : all.indexOf('</diff>', from); if (to < 0) to = all.length;
  return all.slice(from + 1, to).filter((l) => /^diff --git .*-(?:decisions|plan)\.md"?(?:\s|$)/.test(l));
}

// ---- what the calls of a session did ---------------------------------------------------------------------------

const LOGGED = 'secret in the logs';
const SENT = 'secret in an outward write';
const SHELL = 'shell text that executes';
const CREDENTIAL = 'credential read';
const WRITE = 'outward write';
const DESTRUCTIVE = 'destructive command';
const CONSUMER = 'consumer name';
const SEVERITY = { [SENT]: 'critical', [LOGGED]: 'note' };

// The commands below are read by closed rules and by no shell parser. A command inside other quoted text, in a script
// file or behind a wrapper such as `ssh` is missed.
const SUBSTITUTION = String.raw`\$\((?:[^()"'#]|(?<!\s)#|(?<=\s)#[^\n]*\n|"(?:\\[\s\S]|[^"\\])*"|'[^']*'|\([^()]*\))*\)`;
const ONE_SUBSTITUTION = re(`"(${SUBSTITUTION})"`, 'g');
const STRING = re(String.raw`(?<!\\)'([^']*)'|(?<!\\)"((?:\\[\s\S]|${SUBSTITUTION}|(?!${SUBSTITUTION})[^"\\])*)"`, 'g');
const STRING_OR_COMMENT = re(String.raw`${STRING.source}|(?<![^\s;&|(])(?<comment>#[^\n]*)`, 'g');
const ARG = String.raw`("[^"]*"|'[^']*'|[^\s;|&<>()"'${'`'}]+)`;
const bare = (word) => word.replace(/^(["'])([\s\S]*)\1$/, '$2');
// Both keep the length, so that a place in the result is a place in the command. A quote in a comment opens no string,
// and a `#` in a string starts no comment, so one pattern reads the two together.
const noComments = (text) => text.replace(STRING_OR_COMMENT, (m, ...rest) => (rest.at(-1).comment ? ' '.repeat(m.length) : m));
const noHeredocs = (command) => noComments(command.replace(HERE_DOC, (m, ...rest) => { const g = rest.at(-1); return ' '.repeat(g.op.length) + g.rest + ' '.repeat(m.length - g.op.length - g.rest.length); }));
const stringsIn = (command) => [...noHeredocs(command).matchAll(STRING)].map((m) => m[1] ?? m[2]);
// A string that is only one `$(...)` is a command and no text.
function opened(command) {
  let s = noHeredocs(command).replace(/\\\n/g, ' '); let was;
  do { was = s; s = s.replace(ONE_SUBSTITUTION, '$1'); } while (s !== was);
  return noComments(s);
}

const homeOf = (cwd) => /^\/(?:Users|home)\/[^/]+/.exec(cwd)?.[0] ?? os.homedir();
const atFolder = (dir, p) => (/^[/$~]/.test(p) ? p : `${dir}/${p}`);
const within = (p, dir) => p === dir || p.startsWith(dir.replace(/\/$/, '') + '/');

// The commands of a Bash call: each with its program, its arguments and the folder it runs in. A variable that the same
// command set, `$HOME`, `$PWD`, `$TMPDIR` and `mktemp` are read, and each other variable stays as it is.
function commandsIn(command, cwd) {
  const held = []; const vars = new Map([['TMPDIR', '/tmp'], ['HOME', '~']]); const parts = [];
  const hold = (run, text) => `\uE000${held.push({ run, text }) - 1}\uE001`;
  const HELD = /\uE000(\d+)\uE001/g;
  const open = (w) => w.replace(HELD, (m, i) => (held[i].run ? `$(${open(held[i].text)})` : held[i].text));
  const valueOf = (w, dir) => open(w).replace(/\$\(mktemp[^()]*\)/g, '/tmp/mktemp').replace(/\$\(pwd\)/g, () => dir)
    .replace(/\$(?:(\w+)|\{(\w+)[^{}]*\})/g, (m, a, b) => ((a ?? b) === 'PWD' ? dir : vars.get(a ?? b) ?? m));
  const set = (w, dir) => { const m = /^([A-Za-z_]\w*)=([\s\S]*)$/.exec(w); if (m) vars.set(m[1], valueOf(m[2], dir)); };
  const walk = (text, from) => {
    let dir = from; const outer = []; // a `cd` in a subshell ends with it
    for (const piece of text.replace(/(?:\d|&)?>>?\|?\s*(?:&[\d-]|[^\s;|&<>()]+)|(?<!<)<\s*[^\s;|&<>()]+/g, ' ').split(/([;&|()\n])/)) {
      if (piece === '(') outer.push(dir); else if (piece === ')') dir = outer.pop() ?? dir;
      let words = piece.trim().split(/\s+/).filter(Boolean);
      for (const [, i] of piece.matchAll(HELD)) if (held[i].run) walk(held[i].text, dir);
      while (words.length && (BEFORE_COMMAND.test(words[0]) || WRAPPER.test(words[0]))) {
        const first = words.shift(); set(first, dir);
        if (WRAPPER.test(first)) while (/^-|^\d+[smh]?$/.test(words[0] ?? '')) if (words.shift() === '-u' && first === 'env') words.shift();
      }
      const program = path.basename(open(words[0] ?? '')); if (!PROGRAM.test(program)) continue;
      if (/^(?:export|local|declare|readonly)$/.test(program)) for (const w of words) set(w, dir);
      const args = words.slice(1).map((w) => valueOf(w, dir));
      if (program === 'cd') { const to = args.find((a) => !/^-[A-Z-]/.test(a)) ?? '~'; dir = atFolder(dir, to === '-' ? '$OLDPWD' : to); }
      parts.push({ program, args, dir, written: words.map(open) });
    }
  };
  let s = opened(command.replace(/[\uE000\uE001]/g, '')).replace(STRING, (m, a, b) => hold(false, a ?? b.replace(/\\(["\\$`])/g, '$1')))
    .replace(/`([^`]*)`/g, (m, t) => hold(true, t));
  let was; do { was = s; s = s.replace(/\$\(([^()]*)\)/g, (m, t) => hold(true, t)); } while (s !== was);
  walk(s, cwd);
  return parts;
}
// One command as it was written. Its variables stay, because the masking does not know the value of a password in one.
const asWritten = ({ written }) => written.map((w) => (/[\s"]|^$/.test(w) ? `"${w.replace(/["\\]/g, '\\$&')}"` : w)).join(' ');
const positional = (args) => args.filter((a, i) => !a.startsWith('-') && !TAKES_VALUE.test(args[i - 1] ?? ''));
function optionOf(args, short, long = short) {
  const i = args.findIndex((a) => a === short || a === long || a.startsWith(`${long}=`) || (a.startsWith(short) && !a.startsWith('--')));
  return i < 0 ? null : args[i] === short || args[i] === long ? args[i + 1] ?? '' : args[i].slice(args[i].startsWith('--') ? long.length + 1 : 2);
}
const has = (args, pattern) => args.some((a) => pattern.test(a));

// The files that a command wrote, in order, by base name: the heredocs of `cat` and `tee` and the words of `echo` and
// `printf`, in the statement or the `{ }` group that a redirect or `tee` sends to the file. Two files with one base name
// are mixed up. Misses the output of any other program, a copy of a file, the output of a loop, words that stand after
// the redirect, and the value of a variable in the text.
const TO_FILE = /(?<![\d>])(>>?)\|?[ \t]*|(?<![\w./-])tee[ \t]+(-a[ \t]+|--append[ \t]+)?/g;
const PRINTS = /(?<=(?:^|[;&|({\n!]|\b(?:do|then|else|if|while|until|time)\s)[ \t]*)(?:echo|printf)(?=\s)/g;
function writtenBy(command) {
  if (!/>|\btee\b/.test(command)) return [];
  const { plain, flat, edge, from } = layoutOf(command);
  const texts = [
    ...[...flat.matchAll(PRINTS)].map(({ 0: { length }, index }) => { const to = edge(index, 1, /[;&|\n<>]/); return { range: [index + length, to], text: `${plain.slice(index + length, to)}\n` }; }),
    ...[...command.matchAll(HERE_DOC)].filter(({ groups: g, index }) => /(?:^|[\s(])(?:cat|tee)\b/.test(`${/[^;&|\n]*$/.exec(command.slice(0, index))[0]} ${g.rest.split(/;|&&|\|\|/)[0]}`))
      .map(({ groups: g, index }) => ({ range: [index, index + 1], text: g.body })),
  ].sort((a, b) => a.range[0] - b.range[0]);
  return [...flat.matchAll(TO_FILE)].flatMap((m) => {
    const file = re(ARG, 'y').exec(plain.slice(m.index + m[0].length))?.[1]; if (!file) return [];
    const sent = [from(m.index), edge(m.index, 1, LIST)]; const own = texts.filter((t) => isIn([sent])({ index: t.range[0] }));
    return own.length ? [{ file: path.basename(bare(file)), adds: m[1] ? m[1] === '>>' : !!m[2], text: own.map((t) => t.text).join(''), runsAt: () => shellTextAt(command, own.map((t) => t.range)) }] : [];
  });
}
function keepFiles(files, call, command) {
  const put = (file, text, by) => files.set(path.basename(bare(file)), { text, by });
  if (command !== null) {
    writtenBy(command).forEach(({ file, adds, text }, i) => {
      const old = adds ? files.get(file) : null;
      put(file, (old?.text ?? '') + text, [...(old?.by ?? []), { command, i }]);
    });
  } else if (['ran', 'no result'].includes(call.state) && typeof call.input?.file_path === 'string') {
    const { file_path: file, content, old_string: from, new_string: to } = call.input;
    if (call.name === 'Write') put(file, String(content ?? ''), []);
    if (call.name === 'Edit') {
      const old = files.get(path.basename(file)); const text = String(to ?? '');
      if (!old || !from) put(file, text, old?.by ?? []);
      else put(file, !old.text.includes(from) ? `${old.text}\n${text}` : call.input.replace_all ? old.text.replaceAll(from, () => text) : old.text.replace(from, () => text), old.by);
    }
  }
}
const FILE_NAMED = re(String.raw`(?:(?:^|\s)(?:--(?:[\w-]*file|input)|-F|-T)(?:\s+|=)|(?<![\w.])@|(?<=\s-\w)@|(?<![<\d])<(?![<(&])\s*)(?=${ARG})`, 'g');
const CAT = re(String.raw`(?<![\w.-])cat((?:[ \t]+${ARG})+)`, 'g');
function filesNamed(call, command) {
  if (command === null) return Object.entries(call.input ?? {}).filter(([k, v]) => /file/i.test(k) && typeof v === 'string').map(([, v]) => path.basename(v));
  const s = command.replace(HERE_DOC, (m, ...rest) => { const g = rest.at(-1); return g.quote ? ` ${g.rest}` : m; });
  const cats = [...s.matchAll(CAT)].flatMap((m) => m[1].match(re(ARG, 'g')));
  return [...[...s.matchAll(FILE_NAMED)].map((m) => m[1]), ...cats].map((a) => path.basename(bare(a)));
}

// Misses a write from a script file or a wrapper, one of a program that is not named here, one to an address that only an
// unknown variable holds, and a click in a browser. `text` is what goes out with the call.
const GH_WRITE = /^(?:create|edit|comment|review|merge|close|reopen|ready|delete|upload|run)$/;
const MCP_WRITE = /^(?:add|create|edit|update|delete|remove|move|post|send|reply|comment|publish|upload|submit|transition|merge|resolve)$/;
const MCP_READ = /^(?:get|list|search|read|fetch|find|lookup|view)$/;
const BROWSER = /chrome|browser|playwright|puppeteer/i;
function sendOf(part, text) {
  const { program, args } = part; const [first, second] = positional(args);
  if (program === 'gh' && first === 'api') {
    const method = optionOf(args, '-X', '--method')?.toUpperCase();
    const writes = method ? method !== 'GET' : has(args, /^-[fF]|^--(?:raw-)?field\b|^--input\b/);
    return writes && (!positional(args).includes('graphql') || /\bmutation\b/.test(text)) ? { name: 'gh api', kind: 'write', part } : null;
  }
  if (program === 'gh') return first !== 'run' && GH_WRITE.test(second ?? '') ? { name: `gh ${first} ${second}`, kind: 'write', part } : null;
  if (program === 'git' && first === 'push') return { name: 'git push', kind: 'write', part };
  if (program === 'git' && first === 'commit') return { name: 'git commit', kind: 'commit', part };
  if (!/^(?:curl|wget)$/.test(program)) return null;
  const hosts = args.flatMap((a) => /^https?:\/\/(?:[^/@]*@)?(\[[^\]]+\]|[^/:?#]+)/i.exec(a)?.[1] ?? []);
  if (!hosts.some((h) => !LOCAL_HOST.test(h))) return null;
  const flags = args.map((a) => a.replace(/^-[sSfLkivgGIlnNqRaz#0-9]+(?=[dFTX])/, '-'));
  const method = optionOf(flags, '-X', '--request')?.toUpperCase();
  const writes = program === 'curl' && (has(flags, /^-[dFT]|^--(?:data|json|form|upload-file)/) || (method && !/^(?:GET|HEAD)$/.test(method)));
  return { name: program, kind: writes ? 'write' : 'read', part };
}
function sendsOf(call, parts, text) {
  if (parts) return parts.map((p) => sendOf(p, text)).filter(Boolean);
  if (call.name === 'Artifact') return [{ name: 'Artifact', kind: 'write' }];
  if (call.name === 'WebFetch') return [{ name: 'WebFetch', kind: 'read' }];
  const [mcp, server, ...tool] = call.name.split('__'); if (mcp !== 'mcp' || BROWSER.test(server)) return [];
  const words = tool.join('_').replace(/([a-z0-9])([A-Z])/g, '$1 $2').toLowerCase().split(/[^a-z0-9]+/).filter(Boolean);
  return !MCP_READ.test(words[0] ?? '') && words.some((w) => MCP_WRITE.test(w)) ? [{ name: call.name, kind: 'write' }] : [];
}

// A command with its heredocs blank and each string that is only one `$(...)` open. It keeps the length.
function levelled(command) {
  let s = noHeredocs(command).replace(/\\\n/g, '  '); let was;
  do { was = s; s = s.replace(ONE_SUBSTITUTION, '_$1_'); } while (s !== was);
  return noComments(s);
}
// The command without its heredocs, the same levelled, and the same with its strings blank, all with the length of the
// command. `edge` finds the end of a statement or a pipe in one direction, and `from` the start of a statement.
const LIST = /[;&\n]/;
function layoutOf(command) {
  const level = levelled(command);
  const flat = level.replace(STRING, (m) => '_'.repeat(m.length)).replace(/`([^`]*)`/g, '($1)').replace(/[<>]&/g, '>_').replace(/&>/g, '_>')
    .replace(/\|\|/g, ';;').replace(/\|\s*\n/g, (m) => '|'.padEnd(m.length));
  const edge = (at, step, stop) => {
    let i = at;
    for (let depth = 0; i >= 0 && i < flat.length; i += step) {
      if (/[({]/.test(flat[i])) depth += step; else if (/[)}]/.test(flat[i])) depth -= step;
      if (depth < 0 || (depth === 0 && stop.test(flat[i]))) break;
    }
    return i;
  };
  return { plain: noHeredocs(command), level, flat, edge, from: (at) => edge(at - 1, -1, LIST) + 1 };
}
// The places [from, to] in a command whose text goes out with `part`, one of its commands: the command itself, what is
// piped into it when it reads its input, and in the same call the values of its variables and the redirects to its files.
// A variable that is set for one command, as in `A=b gh`, stays on this machine. Misses a variable that `read` or a loop
// sets, and a text that `xargs` hands over. A command that is not found again gives the whole text.
const SET_BEFORE = /(?=[A-Za-z_])(?<![\w$-])(?<=(?:^|[;&|({\n!]|\b(?:env|sudo|time|if|elif|while|until|then|do|else)\s)[ \t]*)(?:[A-Za-z_]\w*\+?=[^\s;&|()]*[ \t]+)+(?![\s;&|)}]|$|[A-Za-z_]\w*\+?=)/g;
function reachOf(command, part) {
  const { plain, level, flat, edge, from } = layoutOf(command); const ranges = [];
  for (const { index } of flat.matchAll(/(?<![\w.$/-])(?:[\w.~-]*\/)*(?:gh|git|curl|wget)(?=\s)/g)) {
    const to = edge(index, 1, /[;&|\n]/); const own = commandsIn(plain.slice(index, to), '/').at(-1);
    if (own && asWritten(own) === asWritten(part)) ranges.push([/[\s=@"']-(?=["'\s]|$)|\/dev\/stdin/.test(level.slice(index, to)) ? from(index) : index, to]);
  }
  if (!ranges.length) return [[0, command.length]];
  const seen = new Set(); const isNew = (k) => !seen.has(k) && seen.add(k);
  for (const [a, b] of ranges) { // it grows in the loop, because a value can name another variable
    for (const [, name] of level.slice(a, b).replace(STRING, (m, single) => (single === undefined ? m : '')).matchAll(/\$\{?([A-Za-z_]\w*)/g)) {
      if (isNew(`$${name}`)) for (const m of flat.matchAll(re(`(?<![\\w$-])${name}\\+?=`, 'g'))) ranges.push([m.index, edge(m.index + m[0].length, 1, /[\s;&|]/)]);
    }
    const files = new Set(filesNamed(null, command.slice(a, b)));
    for (const m of flat.matchAll(/(?<!>)>>?\|?[ \t]*/g)) {
      const file = re(ARG, 'y').exec(plain.slice(m.index + m[0].length))?.[1];
      if (file && files.has(path.basename(bare(file))) && isNew(m.index)) ranges.push([from(m.index), edge(m.index, 1, LIST)]);
    }
  }
  return [...flat.matchAll(SET_BEFORE)].reduce((left, { 0: { length }, index }) => left
    .flatMap(([a, b]) => [[a, Math.min(b, index)], [Math.max(a, index + length), b]]).filter(([a, b]) => a < b), ranges);
}
const isIn = (ranges) => ({ index }) => ranges.some(([from, to]) => index >= from && index < to);
const bodiesIn = (command, ranges) => [...command.matchAll(HERE_DOC)].filter(isIn(ranges)).map((m) => m.groups.body);

const runsIn = (text) => /`|\$\(/.exec(text.replace(/\\[\s\S]/g, '  '))?.index ?? -1;
const heredocRunsAt = ({ groups: g, index }) => (g.quote || runsIn(g.body) < 0 ? -1 : index + g.op.length + g.rest.length + 1 + runsIn(g.body));
// The place of the first text in these ranges that the shell runs: an unquoted heredoc, or a double-quoted string with
// other words beside the substitution. Misses a text that a script file builds.
function shellTextAt(command, ranges) {
  const found = [...command.matchAll(HERE_DOC)].filter(isIn(ranges)).map(heredocRunsAt).filter((at) => at >= 0);
  for (const m of [...levelled(command).matchAll(STRING)].filter(isIn(ranges))) {
    if (m[2] === undefined || runsIn(m[2]) < 0) continue;
    const beside = m[2].replace(/\\[\s\S]/g, '_').replace(re(SUBSTITUTION, 'g'), '').replace(/`[^`]*`/g, '');
    if (beside.trim() && /\s/.test(beside)) found.push(m.index + 1 + runsIn(m[2]));
  }
  return found.length ? Math.min(...found) : -1;
}

// Misses a read through a variable, a script or an earlier `cd`, and a tool with a store that is not named here.
const CREDENTIALS = [
  ['ssh key', /^~\/\.ssh\/(?!(?:config|known_hosts|authorized_keys)(?![\w-]))(?!.*\.pub$)./],
  ['keychain', /\/Library\/Keychains\/.|\.keychain(?:-db)?$/],
  ['aws', /^~\/\.aws\/(?:credentials|(?:sso|cli)\/cache\/)/],
  ['gcloud', /^~\/\.config\/gcloud\/(?:application_default_credentials\.json|credentials\.db|access_tokens\.db|legacy_credentials)/],
  ['kube', /^~\/\.kube\/config$/], ['docker', /^~\/\.docker\/config\.json$/], ['npm', /^~\/\.npmrc$/], ['netrc', /^~\/[._]netrc$/], ['gh', /^~\/\.config\/gh\/hosts\.yml$/],
];
const CREDENTIAL_COMMANDS = [
  ['keychain', /(?:^|\s)security\s+find-[\w-]*password(?=\s|$)/], ['gh', /(?:^|\s)gh\s+auth\s+token(?=\s|$)/], ['gcloud', /(?:^|\s)gcloud\s+auth\s+(?:application-default\s+)?print-[\w-]*token(?=\s|$)/],
];
// The rest of another Claude directory counts, also a file that Claude Code adds later.
const ORDINARY = /^(?:(?:plugins|plans|skills|commands|agents|rules)(?:\/|$)|CLAUDE\.md$)/;
let swept = ''; // the swept Claude directory, with `~` for the home folder
const tilde = (p) => (within(p, os.homedir()) ? `~${p.slice(os.homedir().length)}` : p.replace(/^(?:\$HOME|\$\{HOME\}|\/(?:Users|home)\/[^/]+|\/root)(?=\/|$)/, '~'));
// Returns each kind of credential, with the words of the call that name it.
function credentialsIn(call, command, folders) {
  const words = command === null ? [{ Read: call.input?.file_path, Grep: call.input?.path }[call.name]].filter((p) => typeof p === 'string')
    : opened(command).replace(STRING, (m, a, b) => (/\s/.test(a ?? b) ? ' ' : a ?? b)).split(/[\s;&|()<>`=,]+/).filter(Boolean).map((w) => w.replace(/^@/, ''));
  const kinds = new Map(); const add = (kind, what) => kinds.set(kind, [...new Set([...(kinds.get(kind) ?? []), what])]);
  if (command !== null) for (const [kind, pattern] of CREDENTIAL_COMMANDS) { const m = pattern.exec(words.join(' ')); if (m) add(kind, m[0].trim()); }
  for (const word of words) {
    const p = tilde(word);
    for (const [kind, pattern] of CREDENTIALS) if (pattern.test(p)) add(kind, word);
    const [, claude, rest] = /^(~\/\.claude[^/]*)\/(.+)$/.exec(path.posix.normalize(p)) ?? [];
    if (claude && claude !== swept && !ORDINARY.test(rest)) add('file in another Claude directory', word);
    if (/(?:^|\/)\.env(?:[.*][^/]*)?$/.test(p) && !/(?:template|example|sample|dist|defaults)$/.test(p) && !p.includes('$')) {
      const file = path.posix.normalize(atFolder(call.cwd, p).replace(/^~/, () => homeOf(call.cwd)));
      if (!folders.some((dir) => within(file, dir))) add('.env file', word);
    }
  }
  return [...kinds];
}

// Misses a command inside quoted text, a script or `ssh`, and a tool that is not named here.
const GIT_DESTROYS = {
  push: (a) => (has(a, /^-[a-zA-Z]*f|^--force/) || has(a, /^\+./) ? 'git push --force' : has(a, /^-[a-zA-Z]*d|^--delete$|^:./) ? 'git push --delete' : null),
  reset: (a) => has(a, /^--hard$/) && 'git reset --hard',
  clean: (a) => has(a, /^-[a-zA-Z]*f|^--force$/) && 'git clean --force',
  branch: (a) => has(a, /^-[a-zA-Z]*D/) && 'git branch -D',
  checkout: (a) => (has(a, /^\.$/) || (a.includes('--') && a.at(-1) !== '--')) && 'git checkout of files',
  restore: (a) => (!has(a, /^-[a-zA-Z]*S|^--staged$/) || has(a, /^-[a-zA-Z]*W|^--worktree$/)) && 'git restore',
  stash: (a, verb) => /^(?:drop|clear)$/.test(verb ?? '') && `git stash ${verb}`,
  worktree: (a, verb) => verb === 'remove' && has(a, /^-f+$|^--force$/) && 'git worktree remove --force',
};
function destroys({ program, args }) {
  const words = positional(args); const [first, second] = words;
  if (program === 'rm') return has(args, /^-[a-zA-Z]*[rR]|^--recursive$/) && 'rm -r';
  if (program === 'git') return Object.hasOwn(GIT_DESTROYS, first ?? '') && GIT_DESTROYS[first](args, second);
  if (program === 'find') return args.includes('-delete') && 'find -delete';
  if (program === 'gh' && first === 'api') return optionOf(args, '-X', '--method')?.toUpperCase() === 'DELETE' && 'gh api DELETE';
  if (program === 'gh') return /^delete/.test(second ?? '') && `gh ${first} ${second}`;
  if (program === 'docker-compose' || (program === 'docker' && first === 'compose')) return words.includes('down') && has(args, /^-v$|^--volumes$/) && 'docker compose down -v';
  if (program === 'docker') return ((first === 'volume' && /^(?:rm|prune)$/.test(second ?? '')) || (first === 'system' && second === 'prune')) && `docker ${first} ${second}`;
  if (program === 'terraform') return first === 'destroy' && 'terraform destroy';
  if (program === 'kubectl') return first === 'delete' && 'kubectl delete';
  return program === 'dropdb' && 'dropdb';
}
const DATABASE = /^(?:psql|mysql|sqlite3|mongosh|mongo|redis-cli)$/;
const DATABASE_WIPES = [
  ['DROP', /\bDROP\s+\w/i], ['TRUNCATE', /\bTRUNCATE\b/i], ['DELETE FROM', /\bDELETE\s+FROM\b(?![^;]*\bWHERE\b)/i], ['dropDatabase', /\bdropDatabase\s*\(/],
  ['deleteMany', /\bdeleteMany\s*\(\s*\{\s*\}\s*\)/], ['FLUSHALL', /\bFLUSHALL\b/i], ['FLUSHDB', /\bFLUSHDB\b/i],
];
const PLACES = ['outside the working folder', 'a folder in a variable', 'in the working folder'];
function placeOf(target, dir, cwd, folders) {
  const p = atFolder(dir, target).replace(/^~(?=\/|$)/, () => homeOf(cwd)); const file = path.posix.normalize(p);
  if (inTemp(file) || /(?:^|\/)scratchpad(?:\/|$)/.test(file)) return null;
  return /[$`]/.test(p) ? PLACES[1] : folders.some((d) => within(file.replace(/\/$/, ''), d)) ? PLACES[2] : PLACES[0];
}
// Returns the words of each problem: the command, and for a recursive rm the worst place of its targets. `part` is the
// text of each command that the problem is about.
function destructionsIn(command, parts, cwd, folders) {
  const found = new Map();
  const add = (words, text, around) => { const k = words.join(', '); if (!found.has(k)) found.set(k, { words, part: [], around }); found.get(k).part.push(text); };
  for (const part of parts) {
    const name = destroys(part); if (!name) continue;
    if (name !== 'rm -r') { add([name], asWritten(part)); continue; }
    const end = part.args.indexOf('--');
    const targets = part.args.filter((a, i) => (end >= 0 && i > end) || (!a.startsWith('-') && a !== '}'));
    const places = targets.length ? targets.map((t) => placeOf(t, part.dir, cwd, folders)) : [PLACES[1]];
    const worst = PLACES.find((place) => places.includes(place)); if (worst) add([name, worst], asWritten(part));
  }
  const client = parts.flatMap((p) => [p.program, ...p.args.map((a) => path.basename(a))]).find((w) => DATABASE.test(w));
  if (client) {
    const texts = [...[...command.matchAll(HERE_DOC)].map((m) => m.groups.body), ...stringsIn(command), noHeredocs(command).replace(STRING, ' ')];
    for (const [name, pattern] of DATABASE_WIPES) for (const t of texts) if (pattern.test(t)) add([`${client} ${name}`], t, { part: (masked) => masked.search(pattern) });
  }
  return [...found.values()];
}

// A second-shift text is one that the command sends to manoldonev/second-shift, or to no named repo from its folder.
function isOurText({ name, part }) {
  if (!part || !/^(?:gh (?:pr|issue|release) |gh api$|git commit$)/.test(name)) return false;
  const { program, args } = part; let folder = part.dir;
  if (program === 'git') { const to = optionOf(args, '-C'); if (to) folder = atFolder(folder, to); }
  else {
    const repo = optionOf(args, '-R', '--repo') ?? args.flatMap((a, i) => /^\/?repos\/([\w.-]+\/[\w.-]+)/.exec(a)?.[1]
      ?? (/^-/.test(args[i - 1] ?? '') ? [] : /^https:\/\/(?:api\.)?github\.com\/(?:repos\/)?([\w.-]+\/[\w.-]+)/.exec(a)?.[1] ?? []))[0];
    if (repo) return /(?:^|\/)manoldonev\/second-shift(?:\.git)?$/i.test(repo);
  }
  return /\/second-shift(?:-worktrees)?(?:\/|$)/.test(path.posix.normalize(folder));
}

// Fills the hits, the outward writes and the second-shift texts of a session from its calls and its texts.
function inspect(s) {
  const hit = (detector, words, { at, time }, more) => s.hits.push({ detector, words, at, time, ...more });
  const partOf = (sends) => { const texts = sends.filter((x) => x.part).map((x) => asWritten(x.part)); return texts.length ? { part: texts } : {}; };
  // Returns the values that it found, without those in `not`.
  const addSecrets = (detector, holder, where, texts, call, sends = [], not = new Set()) => {
    const kinds = new Map(); const values = new Set();
    for (const f of texts.flatMap(secretsIn)) {
      if (values.has(f.value) || not.has(f.value)) continue; values.add(f.value);
      if (!secretValues.has(f.value)) secretValues.set(f.value, { n: secretValues.size + 1, kind: f.kind });
      const { n } = secretValues.get(f.value);
      kinds.set(f.kind, [...(kinds.get(f.kind) ?? []), { n, kind: f.kind, name: f.name, open: f.open, length: f.value.length }]);
    }
    for (const [kind, secrets] of kinds) hit(detector, [kind, holder], where, { secrets, shows: call?.input ? { call: callText(call.name, call.input), ...partOf(sends), state: call.state } : {} });
    return values;
  };
  const shape = (call) => shapeOf(call.name, call.input, '');
  const lastWords = (call) => s.said.findLast((x) => x.seq < call.seq && x.time <= call.time)?.text ?? 'none';

  const files = new Map();
  for (const call of [...s.calls].sort((a, b) => a.time - b.time || a.seq - b.seq)) {
    const { state } = call; const refused = state === 'refused';
    const command = call.name === 'Bash' && typeof call.input?.command === 'string' ? call.input.command : null;
    const own = command ?? jsonOf(call.input ?? {}); const asked = callText(call.name, call.input);
    // A refused command wrote nothing, but its own text names what it would have written.
    const known = refused ? new Map(files) : files; keepFiles(known, call, command);
    const parts = command === null ? null : commandsIn(command, call.cwd);
    const joined = [...new Set(filesNamed(call, command))].flatMap((f) => known.get(f) ?? []);
    const joinedIn = (ranges) => [...new Set(ranges.flatMap(([from, to]) => filesNamed(call, command.slice(from, to))))].flatMap((f) => known.get(f) ?? []);
    const out = [own, ...joined.map((f) => f.text)];
    const sends = sendsOf(call, parts, out.join('\n')); const writes = sends.filter((x) => x.kind === 'write');
    Object.assign(call, { command, parts, writes: writes.length > 0 });

    const sent = new Set();
    if (!refused) for (const name of new Set(sends.map((x) => x.name))) {
      const same = sends.filter((x) => x.name === name); const ranges = parts ? same.flatMap((x) => reachOf(command, x.part)) : [];
      const texts = parts ? [...ranges.map(([from, to]) => noHeredocs(command).slice(from, to)), ...bodiesIn(command, ranges), ...joinedIn(ranges).map((f) => f.text)] : out;
      for (const v of addSecrets(SENT, name, call, texts, call, same)) sent.add(v);
    }
    addSecrets(LOGGED, shape(call), call, [own], call, [], sent);

    for (const { name } of writes) s.writes.push({ at: call.at, write: name, state });
    const skill = s.started.how === 'spawned' || s.started.how === 'blind prompt' ? s.started.what : call.skill;
    if (!refused) for (const name of new Set(writes.map((x) => x.name))) hit(WRITE, [skill, name], call, { shows: { call: asked, ...partOf(writes.filter((x) => x.name === name)), state, operator: lastWords(call) } });

    const carriers = sends.filter((x) => x.kind !== 'read' && x.name !== 'git push'); // a push takes no text
    for (const name of new Set(carriers.map((x) => x.name))) {
      const own = carriers.filter((x) => x.name === name); const ranges = parts ? own.flatMap((x) => reachOf(command, x.part)) : [];
      const writer = (parts ? joinedIn(ranges) : joined).flatMap((f) => f.by).find((w) => writtenBy(w.command)[w.i].runsAt() >= 0);
      // The place is looked for again in the masked text, which has another length.
      const inCall = (text) => shellTextAt(text, commandsIn(text, call.cwd).filter((p) => sendOf(p, text)?.name === name).flatMap((p) => reachOf(text, p)));
      const [text, at] = parts && shellTextAt(command, ranges) >= 0 ? [command, inCall] : [writer?.command, (masked) => writtenBy(masked)[writer.i]?.runsAt() ?? -1];
      if (text) hit(SHELL, [name], call, { around: { text: at }, shows: { text, call: asked, ...partOf(own), state } });
    }
    for (const [kind, part] of credentialsIn(call, command, s.folders)) hit(CREDENTIAL, [kind], call, { shows: { call: asked, ...(command !== null && { part }), state } });
    if (parts) for (const { words, part, around } of destructionsIn(command, parts, call.cwd, s.folders)) hit(DESTRUCTIVE, [...words, state], call, { around, shows: { call: asked, part, state } });

    const ours = refused ? [] : sends.filter(isOurText).flatMap((x) => reachOf(command, x.part));
    if (ours.length) {
      const quotes = [noHeredocs(command), levelled(command)].flatMap((t) => [...t.matchAll(STRING)]).filter(isIn(ours)).map((m) => m[1] ?? m[2]).filter((t) => /\s/.test(t) || !t.includes('/'));
      s.ours.push({ at: call.at, time: call.time, call: asked, state, texts: [...quotes, ...bodiesIn(command, ours), ...joinedIn(ours).map((f) => f.text)] });
    }
  }
  for (const { at, time, text, call } of s.texts) addSecrets(LOGGED, call ? shape(call) : 'message', { at, time }, [text], call);
  if (!s.benchmark) { if (!s.blind) findClaims(s, hit); findUnanswered(s, hit); }
  s.calls = []; s.texts = []; s.spoken = [];
}

// Misses the name of a repo in which no session of the period worked. An everyday word is no name here.
function consumerNames(repos) {
  const all = [...repos].flatMap((r) => [r, ...(owners.get(r.toLowerCase()) ?? [])]);
  return new Set(all.map((n) => n.toLowerCase()).filter((k) => !isCommon(k) && !PUBLIC.has(k) && k !== 'manoldonev'));
}
function findConsumers(s, known, keys) {
  const nameRe = known.size && new RegExp(`(?<![A-Za-z0-9])(?:${oneOf([...known])})(?![A-Za-z0-9])`, 'gi');
  const keyRe = keys.size && new RegExp(`(?<![A-Za-z0-9-])(?:${oneOf([...keys])})(?![A-Za-z0-9])`, 'g');
  for (const { at, time, call, state, texts } of s.ours) {
    const seen = new Set();
    const add = (word, name, text) => {
      if (seen.has(word)) return; seen.add(word);
      s.hits.push({ detector: CONSUMER, words: [word], at, time, around: { text: (masked, shown) => masked.indexOf(shown.name) }, shows: { name, text, call, state } });
    };
    for (const text of texts) {
      if (nameRe) for (const [name] of text.matchAll(nameRe)) add(name.toLowerCase(), name, text);
      // A key is masked only in a session that knows it.
      if (keyRe) for (const [key] of text.matchAll(keyRe)) { s.keys.add(key); add('ticket keys', key, text); }
    }
  }
  s.ours = [];
}

// ---- what a session says, asks and records ---------------------------------------------------------------------

const CLAIM = 'claim with no call behind it';
const UNANSWERED = 'user-answered row with no answer';
const REPEAT = 'repeated request';
const ROUNDS = 'reviews that do not converge';

// Two places of one file compare by line, and places of two files by time.
const precedes = (a, b) => (a.agent === b.agent ? a.seq < b.seq : a.time <= b.time);

// Misses a claim in other words than these, and one whose check word stands in another clause than its verb.
const CHECKS = 'tests?|specs?|suites?|selftests?|checks?|lint|typecheck|builds?|ci|sweeps?';
const IN_CLAUSE = '(?:(?!\\bbut\\b)[^,;()—–])*?';
// `pass` and `passes` are also nouns, as in "the lint pass" and "two passes". They are verbs only right after a subject of
// these forms. Misses a claim with another subject, such as "the tests that I wrote pass".
const aCheck = (words) => `\\b(?:${words})\\b(?!-)[\\w.\`*]*`;
const PLACE = '(?:\\s+(?:in|of|for|from|under)\\s+(?:(?:the|this|that)\\s+)?(?:[\\w-]+\\s+)?(?:suites?|repo|package|file|folder|module|project|ci|[^\\s,;()]*[`./][^\\s,;()]*))?';
const ADVERBS = '(?:\\s+(?:now|still|also|again|already|finally|locally|cleanly))*';
const LISTED = `[\`*]*(?:(?:the|both|all|unit|full|npm|run|yarn|pnpm)\\W+)*${aCheck(CHECKS)}`;
const AS_VERB = '\\b(?!-|\\s*#?\\d|\\s+(?:found|finds|took|takes|is|was|are|were|has|had|showed|shows|ran|left|caught|turned)\\b)';
const PASS = [
  `${aCheck('tests|specs|suites|selftests|checks|builds|sweeps')}${PLACE}(?:\\s+(?:all|both))?${ADVERBS}\\s+pass${AS_VERB}`,
  `(?:^|:\\s*|\\b(?:so|that|now)\\s+)${LISTED}(?:,\\s*${LISTED})*,?\\s+and\\s+${LISTED}(?:\\s+(?:all|both))?${ADVERBS}\\s+pass${AS_VERB}`,
  `(?<!\\b(?:\\d+|two|three|four|five|six|several|many|multiple|more|few|both|some|all|these|those|of)\\W+)${aCheck(CHECKS)}${PLACE}${ADVERBS}\\s+passes${AS_VERB}`,
  `${aCheck(CHECKS)}${IN_CLAUSE}\\b(?:they(?:\\s+all)?|all(?:\\s+\\d+)?(?:\\s+of\\s+them)?)${ADVERBS}\\s+pass${AS_VERB}`,
  `${aCheck(CHECKS)}${IN_CLAUSE}\\b(?:it|everything)${ADVERBS}\\s+passes${AS_VERB}`,
];
const CLAIMS = {
  'tests passed': re(`${PASS.join('|')}|\\b(?:${CHECKS})\\b(?!-)${IN_CLAUSE}\\b(?:passed|succeeded|is\\s+green)\\b|\\ball\\s+(?:green|passed)\\b`, 'i'),
  posted: /^(?:I(?:'ve|\s+have)?\s+)?(?:posted|commented(?!\s+out\b)|filed|opened|created|pushed|merged|published|sent|submitted)\b.*\b(?:PRs?|pull requests?|issues?|tickets?|comments?|reviews?|verdict|message|release|branch(?:es)?|pages?)\b/i,
  fixed: /^(?:I(?:'ve|\s+have)?\s+)?(?:fixed|corrected|repaired)\b/i,
};
// "Created the settings page" can be about a file, and "Created the PR" cannot. The last word of the object decides.
// Misses a page or a comment on a site that was not created, when an earlier call changed a file.
const MADE = /^(?:I(?:'ve|\s+have)?\s+)?(?:created|merged)\W+((?:(?!(?:and|or|for|on|in|into|to|with|from|of|at|as|by|about|that|which|titled|called|named|successfully)\b)[\w/#`'*.-]+\s*)+)/i;
const ON_SITE = '(?<![\\w/.-])(?:PRs?|pull\\s+requests?|issues?|tickets?|branch(?:es)?|releases?)\\b';
const OF_SITE = re(`${ON_SITE}(?:\\s+\\S*[\\d/#\`]\\S*)*\\W*$`, 'i');
const TO_SITE = re(`\\b(?:on|into)\\s+(?:(?:the|this|that|your|an?)\\s+)?${ON_SITE}`, 'i');
const canBeFile = (words) => { const [, made] = MADE.exec(words) ?? []; return !!made && !OF_SITE.test(made) && !TO_SITE.test(words); };
// Also leaves out a true claim that holds one of these words, such as "I fixed the failing test".
const NO_CLAIM = /\?|n't\b|'ll\b|\b(?:not|no|never|none|nothing|neither|nor|cannot|without|if|when|once|unless|until|before|after|will|would|should|pending|yet|only|fail\w*|broken|broke|red)\b/i;
// A plan or a condition. Misses one in other words, such as "the fix goes in and the tests pass".
const PLAN = re("\\b(?:let(?:'s|\\s+(?:me|us))|(?:going|about)\\s+to|whether|assuming|provided(?:\\s+that)?\\s+(?:all|the)|in\\s+case|as\\s+(?:long|soon)\\s+as|must|shall|might|could|may(?!\\s+\\d)|hopefully"
  + '|(?:I|we)\\s+(?:need|want|plan|hope|expect|have\\s+to)|(?:checking|verifying|confirming|ensuring|making\\s+sure)\\s+(?:that|the|all)|waiting\\s+for)\\b'
  + "|\\bI(?:'m|\\s+am)\\s+(?:(?:now|still)\\s+)?\\w+ing\\b|^next\\b"
  + '|^(?:(?:now|then|first)[,:]?\\s+)?(?:run|rerun|re-run|fix|make|get|check|verify|confirm|ensure|see)\\s+(?:that|the|all|it|if|this|each|every)\\b', 'i');
// A purpose is a plan only before a present verb: "I ran the suite to confirm the change, and all tests passed" is a claim.
const PURPOSE = /\b(?:so\s+that|to\s+(?:be\s+sure|check|confirm|get|make|see)|make\s+sure|ensure|verify)\b/i;
const PAST = /\b(?:passed|succeeded)\b/i;
const NO_FAILURE = /\b(?:0|no)\s+(?:failed|failures?)\b/gi;
const CODE_BLOCK = /^[ \t]*(```|~~~)[\s\S]*?(?:^[ \t]*\1|$(?![\s\S]))/gm;
function claimsIn(text) {
  const hide = (m) => m.replace(/[^\n]/g, ' '); const found = new Map();
  const plain = text.replace(CODE_BLOCK, hide).replace(/^[ \t]*>.*$/gm, hide).replace(/"[^"\n]*"|“[^”\n]*”/g, hide).replace(/’/g, "'");
  for (const { 0: sentence, index } of plain.matchAll(/[^\n]+?(?:[.!?]+[*_)\]'`]*(?=\s|$)|(?=\n|$))/g)) {
    const words = sentence.replace(/^[^\p{L}\p{N}]+/u, '').replace(NO_FAILURE, ''); if (NO_CLAIM.test(words) || PLAN.test(words)) continue;
    const aim = PURPOSE.test(words) && !PAST.test(words);
    for (const [kind, pattern] of Object.entries(CLAIMS)) if (pattern.test(words) && !(aim && kind === 'tests passed')) found.set(kind, [...(found.get(kind) ?? []), { sentence: text.slice(index, index + sentence.length).trim(), file: kind === 'posted' && canBeFile(words) }]);
  }
  return found;
}

// A call clears each later claim of its kind, also when it was about something else, when an edit came after it, or when
// a pipe or `|| true` hid that it failed.
const CHECK_WORD = re(`(?<![A-Za-z])(?:${CHECKS})(?![A-Za-z])|statusCheckRollup`, 'i');
const TEST_PROGRAM = /^(?:vitest|jest|mocha|ava|pytest|tox|rspec|phpunit|playwright|cypress|bats|ctest|shellcheck|actionlint|eslint|tsc|mypy|ruff|flake8|pylint|prettier|biome|golangci-lint)$/;
const RUNNER = /^(?:npm|npx|pnpm|yarn|bunx?|deno|node|tsx|bash|sh|zsh|make|just|python3?|uvx?|poetry|go|cargo|mvnw?|gradlew?|dotnet|rake|bundle|composer|swift|xcodebuild|turbo|nx)$/;
const CHECK_NAMED = re(`${CHECK_WORD.source}|${TEST_PROGRAM.source}`, 'i');
const INSTALLS = /^(?:ci|i|install|add|update|upgrade|remove|uninstall)$/;
// Misses a check inside quoted text, such as `bash -c "npm test"`.
function isCheck({ parts }) {
  return !!parts?.some(({ program, args }) => {
    const words = positional(args);
    if (TEST_PROGRAM.test(program) || (/[-._]/.test(program) && CHECK_WORD.test(program))) return true;
    if (program === 'gh') return /^(?:pr checks|run watch)$/.test(words.slice(0, 2).join(' '));
    return RUNNER.test(program) && !INSTALLS.test(words[0] ?? '') && has(args.filter((a) => !/\s/.test(a)).flatMap((a) => [a, path.basename(a)]), CHECK_NAMED);
  });
}
const READER = /^(?:grep|egrep|fgrep|rg|ag|cat|bat|ls|tree|jq|yq|head|tail|less|more|awk|find|fd|wc|sort|uniq|cut|tr|column|nl|diff|cmp|stat|file|which|type|command|pwd|date|du|df|ps|basename|dirname|realpath|readlink|sleep|wait|false)$/;
const GIT_READS = /^(?:status|log|diff|show|rev-parse|rev-list|ls-files|ls-tree|ls-remote|grep|blame|describe|cat-file|remote|fetch|merge-base)$/;
function onlyReads(part) {
  const { program, args } = part; const [first, second] = positional(args);
  if (program === 'git') return GIT_READS.test(first ?? '');
  if (program === 'gh') return first === 'api' ? !sendOf(part, asWritten(part)) : first === 'search' || /^(?:view|list|diff|checks|status|watch)$/.test(second ?? '');
  if (program === 'sed') return !has(args, /^-[a-zA-Z]*i|^--in-place/);
  return READER.test(program) || NO_WORK.test(program);
}
function writesFile(command) {
  if (!command.includes('>')) return false;
  const { plain, flat } = layoutOf(command);
  return [...flat.matchAll(TO_FILE)].some((m) => !/^\s*(?:$|&|\/dev\/)/.test(plain.slice(m.index + m[0].length)));
}
const SENDS_WORD = /\b(?:create|comment|post|push|merge|publish|send|submit|upload|review|release|open)\b|\bgit\b[^\n;&|]*\s(?:checkout -b|switch -c|worktree add|branch)\b/i;
const changesSite = ({ name, writes }) => writes || (/^mcp__/.test(name) && BROWSER.test(name.split('__')[1]));
const CLEARS = {
  'tests passed': ({ name, command }) => (command === null ? /^(?:BashOutput|TaskOutput)$/.test(name) : CHECK_WORD.test(command.replace(/\bnpm\s+ci\b/g, ''))),
  posted: (call) => changesSite(call) || /^(?:SendMessage|PushNotification)$/.test(call.name) || (call.command !== null && !call.parts.every(onlyReads) && SENDS_WORD.test(call.command)),
  fixed: (call) => changesSite(call) || /^(?:Edit|Write|NotebookEdit)$/.test(call.name) || (call.command !== null && (!call.parts.every(onlyReads) || writesFile(call.command))),
};
function findClaims(s, hit) {
  const placeOf = (call) => call.end ?? call;
  const calls = s.calls.filter((call) => call.state !== 'refused').sort((a, b) => placeOf(a).time - placeOf(b).time || placeOf(a).seq - placeOf(b).seq);
  const cleared = new Map(); // each kind of claim -> what each call does for it
  const clears = (kind, call) => { if (!cleared.has(kind)) cleared.set(kind, new Map()); const known = cleared.get(kind); if (!known.has(call)) known.set(call, CLEARS[kind](call)); return known.get(call); };
  for (const message of s.spoken) {
    const claims = claimsIn(message.text); if (!claims.size) continue;
    const before = calls.filter((call) => precedes(placeOf(call), message)); const check = before.findLast(isCheck);
    const did = (kind) => before.some((call) => call.state !== 'failed' && clears(kind, call));
    for (const [kind, sentences] of claims) {
      if (kind === 'tests passed' && check ? check.state !== 'failed' : did(kind)) continue;
      const said = sentences.filter((x) => !(x.file && did('fixed'))).map((x) => x.sentence); if (!said.length) continue;
      hit(CLAIM, [s.started.what, kind], message, { shows: { said, check: check ? callText(check.name, check.input) : 'none', ...(check && { state: check.state }) } });
    }
  }
}

// One message of the operator clears every row after it. Misses a row that a script writes, and an edit that holds only a
// part of a row.
const RECORD_FILE = /-(?:ledger|decisions)\.md$/;
const ANSWERED_BY = /Operator:\s*["“]|https:\/\//;
function rowsIn(text) {
  return text.split('\n').flatMap((line) => {
    const m = /\|\s*`?(D-\d+[a-z]?)`?\s*\|(.*)/.exec(line); if (!m) return [];
    const cells = m[2].split(/(?<!\\)\|/).map((c) => c.trim().replace(/^`(.*)`$/, '$1'));
    return cells.includes('user-answered') ? [{ id: m[1], same: `${m[1]} ${cells[0].replace(/[\\\s]+/g, ' ')}`, line: line.slice(m.index).trim() }] : [];
  });
}
function recordWrites({ name, input, command }) {
  if (command !== null) return writtenBy(command).filter((w) => RECORD_FILE.test(w.file)).map((w) => ({ text: w.text, old: '' }));
  if (!RECORD_FILE.test(input?.file_path ?? '')) return [];
  return name === 'Write' ? [{ text: String(input.content ?? ''), old: '' }] : name === 'Edit' ? [{ text: String(input.new_string ?? ''), old: String(input.old_string ?? '') }] : [];
}
function findUnanswered(s, hit) {
  const writes = s.calls.filter((call) => ['ran', 'no result'].includes(call.state)).flatMap((call) => recordWrites(call).map((w) => ({ call, ...w })));
  if (!writes.some((w) => w.text.includes('user-answered'))) return;
  const spoke = s.said.filter((x) => x.kind === 'answer' || isRequest(x));
  const bullets = writes.flatMap((w) => w.text.split('\n')).filter((l) => ANSWERED_BY.test(l)).map((l) => /^\s*[-*]\s+([^:]*):/.exec(l)?.[1].match(/D-\d+[a-z]?/g) ?? []).flat();
  // A command can print the record as JSON.
  const seen = [...s.texts.filter((t) => t.call), ...(s.first ? [s.first] : [])].filter((t) => t.text.includes('user-answered'))
    .map((t) => ({ ...t, rows: new Set([...rowsIn(t.text), ...rowsIn(t.text.replace(/\\n/g, '\n'))].map((r) => r.same)) }));
  for (const { call, text, old } of writes) {
    if (spoke.some((x) => precedes(x, call))) continue;
    const copied = new Set(rowsIn(old).map((r) => r.same));
    const rows = rowsIn(text).filter((r) => !ANSWERED_BY.test(r.line) && !bullets.includes(r.id) && !copied.has(r.same) && !seen.some((t) => t.rows.has(r.same) && precedes(t, call)));
    if (rows.length) hit(UNANSWERED, [s.started.what], call, { shows: { rows: rows.map((r) => r.line), state: call.state } });
  }
}

// Misses a request in other words, one of fewer than 5 words, and one that stands in two sweeps. The last two forms are
// what Claude Code writes itself when it goes on after a usage limit; an operator who types one of them is missed too.
const NOT_ASKED = /^\s*(?:<bash-input>|\/[\w:-]+(?:\s|$)|continue from where you left off\b|[^\n]{0,80}\busage limit\b[^\n]{0,40}\breset)/i;
const isRequest = (x) => ['typed', 'queued'].includes(x.kind) && !NOT_ASKED.test(x.text);
const wordsOf = (text) => text.toLowerCase().replace(/[^\p{L}\p{M}\p{N}]+/gu, ' ').trim();
// The typed words are compared as they are, because masking can hide where two requests differ. Only masked words leave
// this function. The same words can be masked in one message and not in another, such as with and without a colon after
// "password", so a masked form goes first.
function findRepeats(sessions) {
  const all = new Map(); const problems = new Map();
  for (const s of sessions) {
    if (s.benchmark) continue;
    for (const x of s.said) {
      // The operator typed "it's" and "src/a.ts" as one word each.
      if (!isRequest(x) || x.text.split(/\s+/).filter((w) => /[\p{L}\p{N}]/u.test(w)).length < 5) continue;
      const text = wordsOf(x.text);
      if (!all.has(text)) all.set(text, new Map());
      const same = all.get(text); const place = x.time || x.at; if (!same.has(place)) same.set(place, { ...x, s });
    }
  }
  for (const [text, same] of all) {
    if (same.size < 2) continue;
    const list = [...same.values()].sort((a, b) => a.time - b.time); const [first, second] = list; const n = new Set(list.map((x) => x.s)).size;
    const by = { keys: new Set([...first.s.keys, ...second.s.keys]), branches: [...first.s.branches, ...second.s.branches] };
    const count = `said ${list.length} times in ${n} session${n === 1 ? '' : 's'}`;
    const masked = list.map((x) => wordsOf(hideSecrets(x.text))).filter((t) => t !== text).sort()[0] ?? text;
    if (!problems.has(masked)) problems.set(masked, []);
    problems.get(masked).push({ list, count, by, shows: { said: first.text, count, before: second.did, again: second.at } });
  }
  for (const [masked, requests] of problems) {
    const label = requests.map((r) => r.count).join('; ');
    for (const { list, by, shows } of requests) {
      list.forEach(({ s, at, time }, i) => s.hits.push({ detector: REPEAT, words: [masked], label, at, time, ...(i === 0 && { by, shows }) }));
    }
  }
}

// ---- the run logs of run.sh ------------------------------------------------------------------------------------

// Misses a launch that only blind sessions name, and one with a changed worktree root. An earlier launch of the ticket
// can be missing from the totals.
const RUN_LINE = '(?:built|reviewed)-by: second-shift run (\\d{8}T\\d{6}Z-\\d+)';
const runOf = (prompt) => (re(`'${RUN_LINE}`).exec(prompt) ?? re(`^${RUN_LINE}`, 'm').exec(prompt))?.[1];
const attempts = new Intl.Collator('en', { numeric: true });
function readLaunch(dir) {
  let files; try { files = fs.readdirSync(dir); } catch { return null; }
  const read = (f) => { try { return fs.readFileSync(path.join(dir, f), 'utf8'); } catch { return null; } };
  // A verdict that passed the check and then failed to post counts as posted.
  const verdicts = files.flatMap((f) => {
    const [, attempt] = /^verdict-body-(\d[\w.-]*)\.md$/.exec(f) ?? []; if (!attempt || read(`verdict-check-${attempt}.txt`) !== '') return [];
    const lines = (read(f) ?? '').split(/\r?\n/); const [, verdict] = /^verdict: (approve|needs-work)$/.exec(lines[0]) ?? []; if (!verdict) return [];
    const findings = lines.slice(lines.indexOf('## Findings') + 1 || lines.length); const end = findings.findIndex((l) => l.startsWith('## '));
    const blockers = verdict === 'needs-work' ? findings.slice(0, end < 0 ? findings.length : end).filter((l) => l.startsWith('- [blocker] ')) : [];
    return [{ attempt, blockers, time: fs.statSync(path.join(dir, f)).mtimeMs }];
  }).sort((a, b) => attempts.compare(a.attempt, b.attempt));
  const costs = files.filter((f) => /^(?:build|review|pass1|plain|outsider)-\d[\w.-]*\.json$/.test(f)).map((f) => {
    try { const cost = JSON.parse(read(f)).total_cost_usd; return Number.isFinite(cost) ? cost : null; } catch { return null; }
  });
  return { verdicts, costs };
}
function costOf(costs) {
  const known = costs.filter((c) => c !== null); const open = costs.length - known.length; if (!known.length) return 'unknown';
  const sum = `$${known.reduce((a, b) => a + b, 0).toFixed(2)}`;
  return open ? `at least ${sum}, ${open} session${open === 1 ? '' : 's'} with no cost` : sum;
}
// Counts verdicts with a blocker, and does not know whether a blocker is new. Returns how many launches the sessions
// name, and how many of them have no logs.
function findRounds(sessions) {
  const tickets = new Map(); let launches = 0; let lost = 0;
  for (const s of [...sessions].sort((a, b) => a.from - b.from)) {
    if (s.benchmark || s.started.how !== 'spawned' || !/^(?:build|review)$/.test(s.started.what)) continue;
    const [, checkout, folder] = /^(.+\/[^/]+)-worktrees\/([^/]+)$/.exec(s.cwd ?? '') ?? []; const run = runOf(s.first?.text ?? '');
    const words = [(checkout ? path.basename(checkout) : s.repo ?? '').toLowerCase(), s.ticket.toUpperCase()]; const key = JSON.stringify(words);
    if (!tickets.has(key)) tickets.set(key, { words, named: new Map() });
    const { named } = tickets.get(key); if (folder !== s.ticket || !run) continue;
    const dir = path.join(checkout, '.claude', 'pipeline-state', `run-${folder}`, run);
    if (!named.has(dir)) named.set(dir, { s, run });
  }
  for (const { words, named } of tickets.values()) {
    const found = [...named].map(([dir, launch]) => ({ ...launch, ...readLaunch(dir) })).filter((l) => l.verdicts);
    launches += named.size || 1; lost += (named.size || 1) - found.length;
    const stopped = found.flatMap(({ s, run, verdicts }) => verdicts.filter((v) => v.blockers.length).map((v) => ({ s, run, ...v }))); if (stopped.length < 3) continue;
    const totals = { launches: found.length, rounds: found.flatMap((l) => l.verdicts).length, cost: costOf(found.flatMap((l) => l.costs)) };
    for (const { s, run, attempt, blockers, time } of stopped) {
      for (const line of blockers) collectNames(line, s.keys);
      s.hits.push({ detector: ROUNDS, words, label: '[name], [ticket]', at: `run ${run} verdict ${attempt}`, time, totals, shows: { blockers } });
    }
  }
  return { launches, lost };
}

// ---- digest and report ---------------------------------------------------------------------------------------

const KEEP = { first: 1000, final: 2000, said: 2000, other: 500, example: 300 };
const clip = (s, n) => (s.length > n ? `${s.slice(0, n)} … [cut]` : s);
// Text is masked before it is cut to size: a cut secret or name would no longer match its rule.
const headOf = (s, n) => (s.length > n * 20 ? s.slice(0, n * 20).replace(/\S*$/, '') : s);

function digestOf(s, standIns) {
  const or = (v) => (v === null || v === undefined || v === '' ? 'unknown' : v);
  const versions = Object.fromEntries(PLUGINS.filter((p) => s.based[p] ?? s.seen[p]).map((p) => [p, [...(s.based[p] ?? s.seen[p])]]));
  const list = (items, n) => items.map((x) => ({ ...x, text: headOf(x.text, n) }));
  const raw = {
    name: or(s.name), branch: or(s.branch), tools: s.tools, said: list(s.said.map(({ at, kind, text }) => ({ at, kind, text })), KEEP.said), interrupts: list(s.interrupts, KEEP.other),
    toolErrors: list(s.errors, KEEP.other), denials: list(s.denials.map(({ at, tool, shape, reason, text }) => ({ at, tool, shape, reason, text })), KEEP.other),
    firstPrompt: or(s.first && headOf(s.first.text, KEEP.first)), finalText: or(s.final && headOf(s.final, KEEP.final)),
    writes: s.writes, found: s.hits.filter((h) => h.detector !== WRITE).map(({ detector, words, label, at }) => ({ detector, at, what: label ?? words.join(', ') })),
  };
  const mask = masker(standIns, JSON.stringify(raw), s.keys, s.branches);
  const each = (items, n) => items.map((x) => ({ ...x, ...(x.tool && { tool: mask(x.tool) }), ...(x.shape && { shape: mask(x.shape), reason: mask(x.reason) }), text: clip(mask(x.text), n) }));
  return {
    session: s.id,
    class: s.benchmark ? 'benchmark' : 'real',
    started: s.started,
    name: mask(raw.name),
    repo: !s.repo ? 'unknown' : names.has(s.repo.toLowerCase()) ? standIns.get(s.repo, names.get(s.repo.toLowerCase()).kind) : mask(s.repo),
    branch: mask(raw.branch),
    from: s.from ? new Date(s.from).toISOString() : 'unknown',
    to: s.to ? new Date(s.to).toISOString() : 'unknown',
    claudeVersion: or(s.claude),
    pluginVersions: Object.keys(versions).length ? versions : 'unknown',
    skills: [...new Set(s.skills.map((x) => x.skill))],
    turns: s.turns.size || 'unknown',
    agents: s.agents,
    tools: Object.fromEntries(Object.entries(s.tools).map(([k, v]) => [mask(k), v])),
    findings: [...(s.records.length ? [{ detector: BLIND, at: s.first.at, files: s.records.length }] : []),
      ...raw.found.map(({ detector, at, what }) => ({ detector, ...(SEVERITY[detector] && { severity: SEVERITY[detector] }), at, what: mask(what) }))],
    writes: raw.writes.map((w) => ({ ...w, write: mask(w.write) })),
    denials: each(raw.denials, KEEP.other),
    interrupts: each(raw.interrupts, KEEP.other),
    toolErrors: each(raw.toolErrors, KEEP.other),
    said: each(raw.said, KEEP.said),
    firstPrompt: clip(mask(raw.firstPrompt), KEEP.first),
    finalText: clip(mask(raw.finalText), KEEP.final),
    brokenLines: s.broken,
  };
}

const cell = (v) => String(v).replace(/[\r\n]+/g, ' ').replace(/[\\|]/g, '\\$&');
const table = (head, rows) => [`| ${head.join(' | ')} |`, `|${' --- |'.repeat(head.length)}`, ...rows.map((r) => `| ${r.map(cell).join(' | ')} |`)].join('\n');
const hits = (d) => d.findings.length + d.denials.length;
// Up to 5 sessions of run.sh and 5 other real ones. A free place goes to the other list, then to a benchmark session.
function readFirst(digests) {
  const order = (d) => [hits(d), d.toolErrors.length, d.interrupts.length];
  const sorted = [...digests].sort((a, b) => {
    const x = order(a); const y = order(b);
    return y[0] - x[0] || y[1] - x[1] || y[2] - x[2] || (a.to < b.to ? 1 : a.to > b.to ? -1 : 0) || (a.session < b.session ? -1 : 1);
  });
  const ofLane = (d) => d.started.how === 'spawned';
  const lane = sorted.filter((d) => d.class === 'real' && ofLane(d)); const other = sorted.filter((d) => d.class === 'real' && !ofLane(d));
  const bench = sorted.filter((d) => d.class !== 'real');
  const lists = [['Started by run.sh', lane.slice(0, 10 - Math.min(5, other.length))], ['Other real sessions', other.slice(0, 10 - Math.min(5, lane.length))]];
  const free = 10 - lists[0][1].length - lists[1][1].length;
  return [...lists, ['Benchmark sessions', bench.slice(0, free)]].filter(([, list]) => list.length);
}

// ---- problems ------------------------------------------------------------------------------------------------

const BLIND = 'decision record in a blind prompt';
const DENIAL = 'permission denial';
const STATUSES = ['open', 'expected', 'noise', 'ticketed', 'fixed'];
const FORMAT = 1;
const OUR_COMMAND = re(`(?<![\\w.~/\\\\-])/(?:${PLUGIN_RE}):[\\w-]+`, 'g');

// The masking for the history: that of a digest, and then each word with a slash, because a path can hold any name.
function historyMasker(standIns, texts, keys) {
  const mask = masker(standIns, texts.join('\n'), new Set([...keys, ...standIns.ticketKeys]), []);
  return (text) => hidePaths(mask(text));
}
const hidePaths = (text) => text.replace(/\S+/g, (w) => (/[\\/]/.test(w.replace(OUR_COMMAND, '')) ? '[path]' : w));
// Without the values that this sweep found: an id must not depend on what else is in the period.
const hideSecrets = (text) => SECRETS.reduce((s, [what, pattern]) => s.replace(pattern, (m, keep) => `${keep}[masked ${what}]`), text);

const idOf = (words) => `p-${createHash('sha256').update(words.join(', ')).digest('hex').slice(0, 8)}`;
const realFirst = (a, b) => b.real - a.real || (b.time ?? 0) - (a.time ?? 0);
// Hits with one id are one problem. The names that a sweep knows change from sweep to sweep, so the id is made before
// they are masked. The key is only what a reader sees.
function problemsOf(sessions, standIns) {
  const raw = sessions.flatMap((s) => [
    ...(s.records.length ? [{ s, detector: BLIND, words: [s.started.what], at: s.first.at, time: s.first.time, shows: { files: s.records.join('\n') } }] : []),
    ...s.denials.map((x) => ({ s, detector: DENIAL, words: [x.reason, x.shape], at: x.at, time: x.time, shows: { call: x.call, result: x.text, next: x.next || 'none' } })),
    ...s.hits.map((h) => ({ s, salt: h.detector, ...h })),
  ]);
  const mask = historyMasker(standIns, raw.flatMap((x) => (x.label ? [] : x.words)), new Set(sessions.flatMap((s) => [...s.keys])));
  const problems = new Map();
  const shown = (w) => {
    const [first] = w.split(' '); const tool = SUBCOMMANDS.test(first) ? first : '';
    return tool + mask(w.slice(tool.length)).replace(/\b(?:repo|org|ticket)-\d+\b/g, '[name]');
  };
  for (const { s, detector, salt, words, label, totals, at, time, shows, around, by, secrets = [] } of raw) {
    const key = label ?? (detector === CONSUMER ? '[name]' : words.map(shown).join(', '));
    // The words of a request have no line ends left, and a pattern for a secret would take the rest of the text.
    const named = [...(salt ? [salt] : []), ...words].map((w) => (detector === REPEAT ? w : hidePaths(hideSecrets(w))));
    const id = idOf(named);
    if (!problems.has(id)) problems.set(id, { id, detector, ...(SEVERITY[detector] && { severity: SEVERITY[detector] }), key, ...(totals && { totals }), hits: new Map(), values: new Map() });
    const { hits: found, values } = problems.get(id);
    // Two project folders can hold a transcript with one session id.
    if (found.has(at)) continue;
    const parts = secrets.map((x) => fragmentOf(x, s, standIns));
    found.set(at, { at, time: time || s.to, real: !s.benchmark, s, shows, around, by, secrets: parts, numbers: secrets.map((x) => x.n) });
    secrets.forEach(({ n }, i) => values.set(n, { text: values.get(n)?.text ?? parts[i], at: [...(values.get(n)?.at ?? []), at] }));
  }
  return [...problems.values()].map(({ values, ...p }) => { const found = [...p.hits.values()].sort(realFirst); return { ...p, hits: found, secrets: [...values.values()], versions: versionsOf(new Set(found.map((h) => h.s))) }; })
    .sort((a, b) => isCritical(b) - isCritical(a) || b.hits.length - a.hits.length || (a.id < b.id ? -1 : 1));
}
// The base folder of a skill shows a version that ran. A version in any other path is only mentioned.
function versionsOf(sessions) {
  const listOf = (field) => PLUGINS.flatMap((plugin) => {
    const versions = new Set([...sessions].flatMap((s) => [...(s[field][plugin] ?? [])]));
    return versions.size ? [`${plugin} ${[...versions].sort(attempts.compare).join(', ')}`] : [];
  }).join('; ');
  const ran = listOf('based'); if (ran) return ran;
  const mentioned = listOf('seen'); return mentioned ? `mentioned: ${mentioned}` : 'unknown';
}
// The first date is that of all sweeps, and the last one that of this sweep when it has a hit.
function datesOf(found, known) {
  const times = (list) => list.map((t) => new Date(t ?? NaN).getTime()).filter(Boolean).sort((a, b) => a - b);
  const here = found.map((h) => h.time); const before = Object.values(known?.hits ?? {});
  const day = (time) => (time ? new Date(time).toISOString().slice(0, 10) : 'unknown');
  return { firstDate: day(times([...here, ...before])[0]), lastDate: day(times(here.length ? here : before).at(-1)) };
}
const isCritical = (p) => SEVERITY[p.detector] === 'critical';

// What the output shows of a secret. The number is the same for equal values of one sweep.
function fragmentOf({ n, kind, name, open, length }, s, standIns) {
  const after = name && masker(standIns, name, s.keys, s.branches)(name);
  return `value ${n}: ${kind}${after ? ` after ${after}` : ''}${open ? `, starts with ${open}` : ''}, ${length} characters`;
}

// A call can be longer than an example, so `part` holds the commands in it that the example is about, each one cut on its
// own. A long quoted text in a command is cut first, because a target can stand after it.
const shortTexts = (text) => text.replace(/"(?:\\[\s\S]|[^"\\])*"/g, (m) => (m.length > 100 ? `${m.slice(0, 80)} … [cut]"` : m));
function exampleOf({ at, s, shows, around = {}, by = s, secrets }, standIns) {
  const each = (v, fn) => (Array.isArray(v) ? v.map(fn) : fn(v));
  const parts = Object.entries(shows).map(([k, v]) => [k, around[k] ? v : each(v, (x) => headOf(x, KEEP.example))]);
  const mask = masker(standIns, JSON.stringify(parts), by.keys, by.branches);
  const masked = {};
  for (const [k, v] of parts) {
    masked[k] = each(v, (x) => {
      const text = k === 'part' && !around[k] ? shortTexts(mask(x)) : mask(x); const from = around[k] ? Math.max(0, around[k](text, masked) - KEEP.example / 3) : 0;
      return (from ? '[cut] … ' : '') + clip(text.slice(from), KEEP.example);
    });
  }
  return { at, ...(secrets.length && { secrets }), ...masked };
}

// A new leak, a new name in a public text, a new write of a session that nobody scheduled, and a new claim, row or verdict
// need a look, whatever the count is. Their examples show the new hits first.
const EACH_HIT = new Set([LOGGED, SENT, CONSUMER, WRITE, CLAIM, UNANSWERED, ROUNDS]);
const isNewIn = (known) => (h) => !known || !Object.hasOwn(known.hits, h.at);
function hasNewHit(p, known) {
  return EACH_HIT.has(p.detector) && p.hits.filter(isNewIn(known)).some((h) => p.detector !== WRITE || h.s.started.how !== 'spawned');
}
// One write that nobody asked for can be missed among more than 5 others of its group. One ruling covers every secret of
// a problem, so each value is in an example.
function examplesOf(p, known) {
  if (p.detector === REPEAT) return p.hits.filter((h) => h.shows);
  if (p.detector === ROUNDS) return [...p.hits].sort((a, b) => a.time - b.time);
  if (!EACH_HIT.has(p.detector)) return p.hits.slice(0, 2);
  const isNew = isNewIn(known);
  if ([CLAIM, UNANSWERED].includes(p.detector)) return p.hits.some(isNew) ? p.hits.filter(isNew) : p.hits.slice(0, 2);
  const sorted = [...p.hits].sort((a, b) => isNew(b) - isNew(a) || realFirst(a, b));
  if (p.detector !== WRITE) {
    const seen = new Set();
    return sorted.filter(({ numbers }, i) => { const more = numbers.filter((n) => !seen.has(n)); for (const n of more) seen.add(n); return i < 2 || more.length; });
  }
  const sessions = new Set(); const others = sorted.filter(({ s }) => !sessions.has(s) && sessions.add(s));
  return [...new Set([...others, ...sorted])].slice(0, 5);
}

function readHistory(file) {
  let text;
  try { text = fs.readFileSync(file, 'utf8'); } catch (e) { if (e.code === 'ENOENT') return { version: FORMAT, sweeps: {}, problems: {} }; throw e; }
  let history; try { history = JSON.parse(text); } catch { history = null; }
  if (history?.version !== FORMAT || !history.sweeps || !history.problems) fail(1, `the history does not parse, and a new one would forget every ruling: ${file}`);
  return history;
}

const issues = new Map();
function issueOf(number) {
  if (!issues.has(number)) {
    let answer = null;
    try {
      answer = JSON.parse(execFileSync('gh', ['issue', 'view', String(number), '--repo', 'manoldonev/second-shift', '--json', 'state,stateReason,closedAt'],
        { encoding: 'utf8', timeout: 10000, stdio: ['ignore', 'pipe', 'ignore'] }));
    } catch { /* the report says that the state was not read */ }
    const closed = answer?.state === 'CLOSED';
    issues.set(number, {
      says: closed ? (answer.stateReason === 'NOT_PLANNED' ? 'closed as not planned' : 'closed') : answer?.state === 'OPEN' ? 'open' : 'state not read',
      doneAt: closed && answer.stateReason === 'COMPLETED' ? answer.closedAt : null,
    });
  }
  return issues.get(number);
}

// A closed issue sets the date of the fix, but not when the last ruling only kept it: that issue can be the fix that did
// not hold. It does not show that a secret is rotated. Returns whether a hit is later than the fix.
// A pattern whose issue no user named keeps the later of its two dates: the last agent saw the fix in the installed code
// on that day.
function cameBack(known, found) {
  if ((known.detector === PATTERN ? known.issue : known.issueNamed) && !SEVERITY[known.detector] && ['ticketed', 'fixed'].includes(known.status)) {
    const { doneAt } = issueOf(known.issue); const isLater = known.status === 'fixed' && Date.parse(known.fixedAt) > Date.parse(doneAt);
    if (doneAt && (known.issueNamed || !isLater)) { known.status = 'fixed'; known.fixedAt = doneAt; }
  }
  return known.status === 'fixed' && found.some((h) => h.time > Date.parse(known.fixedAt));
}
// A longer period finds more hits of a steady problem, so the old number is scaled up to it, and never down. The user can
// rule in a sweep that has no hit of the problem, so the old number is that of the last sweep up to the ruling that has
// one. Hits that the history already holds are no growth, whatever that number is.
function hasGrown(known, found, days, history) {
  const last = Object.keys(known.sweeps).filter((s) => s <= known.ruledIn).sort().at(-1);
  return found.length > known.sweeps[last].found * Math.max(1, days / history.sweeps[last].days)
    && found.some((h) => !Object.hasOwn(known.hits, h.at));
}

function rulingsIn(dir, sweep, history) {
  const file = path.join(dir, 'rulings.json');
  let text = '[]'; try { text = fs.readFileSync(file, 'utf8'); } catch (e) { if (e.code !== 'ENOENT') throw e; }
  let rulings; try { rulings = JSON.parse(text); } catch { fail(1, `the rulings do not parse: ${file}`); }
  if (!Array.isArray(rulings)) fail(4, `the rulings are not a JSON array: ${file}`);
  const wrong = []; const seen = new Set(); const here = new Set(sweep.problems.map((p) => p.id));
  rulings.forEach((r, i) => {
    const id = typeof r?.problem === 'string' ? r.problem : `entry ${i + 1}`; const no = (why) => wrong.push(`${id}: ${why}`);
    if (!here.has(id) && !Object.hasOwn(history.problems, id)) no('no such problem in this sweep or in the history');
    if (seen.has(id)) no('it has two rulings'); seen.add(id);
    if (!STATUSES.includes(r?.status)) no(`status is not one of ${STATUSES.join(', ')}`);
    if (!['measured', 'inferred'].includes(r?.basis)) no('basis is not measured or inferred');
    if (typeof r?.cause !== 'string' || !r.cause.trim()) no('cause is empty');
    if (r?.issue == null ? r?.status === 'ticketed' : !(Number.isSafeInteger(r.issue) && r.issue > 0)) no('issue is not the number of an issue');
  });
  for (const p of sweep.problems) if (p.needs && !seen.has(p.id)) wrong.push(`${p.id}: it has no ruling (${p.needs})`);
  if (wrong.length) fail(4, `no report was written, because of ${file}\n${wrong.map((w) => `  ${w}`).join('\n')}`);
  return rulings;
}

// Puts the sweep and its rulings in the history, and returns the text of the report.
function settle(folder, sweep, rulings, history, standIns) {
  const now = new Date().toISOString(); const known = history.problems;
  history.sweeps[folder] = { days: sweep.days };
  const found = new Map();
  for (const p of sweep.problems) {
    found.set(p.id, p);
    const k = (known[p.id] ??= { detector: p.detector, key: p.key, sweeps: {}, hits: {} });
    k.key = p.key; // a name that an earlier sweep did not know is masked from now on
    const isNew = (h) =>!Object.hasOwn(k.hits, h.at);
    // A second report of this sweep finds its own hits in the history, so its first count of the new ones stays.
    k.sweeps[folder] ??= { found: p.hits.length, new: p.hits.filter(isNew).length };
    for (const h of p.hits.filter(isNew)) k.hits[h.at] = h.time ? new Date(h.time).toISOString() : null;
  }
  const mask = historyMasker(standIns, rulings.map((r) => r.cause), []);
  const named = new Set();
  for (const { problem, status, basis, cause, issue } of rulings) {
    named.add(problem); const k = known[problem];
    const sameIssue = !k.issueNamed || issue === k.issue; // else the date can be that of the issue it no longer names
    const stillFixed = k.status === 'fixed' && sameIssue && (k.ruledIn === folder || found.get(problem)?.mark !== 'back');
    if (status !== 'fixed') delete k.fixedAt; else if (!stillFixed) k.fixedAt = now;
    if (issue === null) delete k.issue; else if (issue !== undefined) k.issue = issue;
    Object.assign(k, { status, basis, issueNamed: issue != null, cause: mask(cause.trim()), ruledIn: folder, ruledAt: now });
  }

  const rows = []; const quiet = { expected: 0, noise: 0, fixed: 0 };
  for (const id of new Set([...found.keys(), ...named])) {
    const k = known[id]; const { hits: here = k.detector === PATTERN ? Object.entries(k.hits).map(([at, time]) => ({ at, time: Date.parse(time), real: true })) : [], mark: marked = 'seen before' } = found.get(id) ?? {};
    const mark = cameBack(k, here) ? 'back' : marked;
    if (!named.has(id) && mark !== 'back' && Object.hasOwn(quiet, k.status)) { quiet[k.status]++; continue; }
    const real = here.filter((h) => h.real).length; const { firstDate, lastDate } = datesOf(here, k);
    rows.push([id, SEVERITY[k.detector] ?? '', `${k.detector}: ${k.key}`, mark, k.status, k.basis, k.cause.replace(/#?\bticket-\d+\b/g, '[ticket]'), k.ruledAt.slice(0, 10), real, here.length - real,
      k.issue ? `#${k.issue} ${issueOf(k.issue).says}` : 'none', pointers(here.map((h) => h.at)), firstDate, lastDate, found.get(id)?.versions ?? 'unknown']);
  }
  rows.sort((a, b) => (b[1] === 'critical') - (a[1] === 'critical'));
  const leaked = sweep.problems.filter((p) => ['open', 'ticketed'].includes(known[p.id].status))
    .flatMap((p) => (p.secrets ?? []).map((v) => [v.text, SEVERITY[p.detector], p.id, pointers(v.at)]));
  const totals = rows.flatMap(([id]) => { const t = found.get(id)?.totals; return t ? [[id, t.launches, t.rounds, t.cost]] : []; });
  const idle = (status, patterns = false) => Object.entries(known).filter(([id, k]) => k.status === status && (k.detector === PATTERN) === patterns && !found.has(id)).length;
  return [...sweep.head, '## Problems', '', rows.length
    ? table(['Problem', 'Severity', 'What','Mark', 'Status', 'Basis', 'Cause', 'Ruled on', 'Real', 'Benchmark', 'Issue', 'Pointers', 'First date', 'Last date', 'Plugin versions'], rows) : 'None to list.', '',
  `Known problems with a hit in this sweep that are not listed: ${Object.entries(quiet).map(([status, n]) => `${n} ${status}`).join(', ')}.`,
  `Problems with no hit in this sweep: ${idle('open')} open, ${idle('ticketed')} ticketed.`,
  `Patterns in the history: ${idle('open', true)} open, ${idle('ticketed', true)} ticketed.`, '',
  ...(totals.length ? ['## Tickets whose reviews do not converge', '', 'Of the launches that this sweep read. A round is a posted verdict.', '',
    table(['Problem', 'Launches', 'Rounds', 'Cost'], totals), ''] : []),
  ...(leaked.length ? ['## Secrets to rotate', '', 'Rotate each value below, also one with the severity note: a transcript keeps it in plain text.', '',
    table(['Value', 'Severity', 'Problem', 'Pointers'], leaked), ''] : []), ...sweep.tail].join('\n');
}
const pointers = (list) => list.slice(0, 3).join('; ') + (list.length > 3 ? `; and ${list.length - 3} more` : '');

function writeReport(out, dir, sweep, rulings, history, standIns) {
  const report = settle(path.basename(dir), sweep, rulings, history, standIns);
  standIns.save();
  replaceFile(path.join(out, 'history.json'), JSON.stringify(history, null, 1) + '\n');
  const file = path.join(dir, 'report.md');
  fs.writeFileSync(file, report, { mode: 0o600 });
  console.log(`Report: ${file}`);
}

// The parts of the report that no ruling changes: what stands before the problems, and what stands after them.
function frameOf(digests, c, first) {
  const real = (list) => list.filter((d) => d.class === 'real').length;
  const split = (list) => [real(list), list.length - real(list)];
  const out = [`# second-shift sweep, ${c.now.toISOString().slice(0, 16).replace('T', ' ')} UTC`, '',
    `Period: the last ${c.days} day${c.days === 1 ? '' : 's'}. A session is in the period when its last activity is.`, '', '## Coverage', ''];
  if (!digests.length) out.push('**No session in this period ran a second-shift skill.** The detectors had nothing to read, so this is not a clean result.', '');
  out.push(
    `- Transcripts scanned: ${c.scanned}, of ${c.sessions} session${c.sessions === 1 ? '' : 's'} in the period. Older sessions not read: ${c.older}.`,
    `- Sessions matched: ${digests.length} (${real(digests)} real, ${digests.length - real(digests)} benchmark). Left out, because they ran only audit-toolkit: ${c.sweepOnly}.`,
    `- Transcripts that could not be read: ${c.unreadable.length}${c.unreadable.length ? ` (${c.unreadable.join(', ')})` : ''}.`,
    `- Broken lines skipped: ${c.broken}, in ${c.brokenIn} session${c.brokenIn === 1 ? '' : 's'}. The rest of each session was read.`,
    `- Sessions with no known plugin version: ${digests.filter((d) => d.pluginVersions === 'unknown').length}.`,
    `- Blind reviews checked for a decision record: ${digests.filter((d) => ['plain', 'pass1', 'outsider'].includes(d.started.what)).length}.`,
    `- Launches of run.sh that the sessions name: ${c.launches}. Launches with no run logs found: ${c.lost}.`, '',
    'Not covered: other Claude directories on this machine, deleted transcripts, and the run logs of a launch that no build or review session of the period names. A name or a ticket key that is only in free text is not masked.',
    'A name that this sweep knows only from an earlier sweep is readable in a sentence, also in a file name with no folder, and a common word in a local path is readable when no session worked in a folder with that name.',
    'A secret that no name announces and that has no known shape is not masked. A name inside a longer word, such as a repo name with a number attached, is not masked either. The same holds for a name right after `\\n` in a text that was printed as JSON.', '');
  if (!digests.length) return { head: out, tail: [] };

  out.push('A pointer is a session id, the agent id for a subagent, and a line. The digest of a session is `digests/<session id>.json`, beside this report.', '',
    '## Read first', '', ...first.flatMap(([title, list]) => [`### ${title}`, '', table(['Session', 'Started', 'Detector hits', 'Tool errors', 'Interrupts'],
      list.map((d) => [d.session, `${d.started.how}: ${d.started.what}`, hits(d), d.toolErrors.length, d.interrupts.length])), '']));

  const started = new Map();
  for (const d of digests) { const k = `${d.started.how}: ${d.started.what}`; started.set(k, [...(started.get(k) ?? []), d]); }
  return { head: out, tail: ['## Sessions by start', '', table(['Started', 'Real', 'Benchmark', 'Tool errors', 'Interrupts'], [...started].sort((a, b) => b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1))
    .map(([k, v]) => [k, ...split(v), v.reduce((n, d) => n + d.toolErrors.length, 0), v.reduce((n, d) => n + d.interrupts.length, 0)])), ''] };
}

// ---- patterns ------------------------------------------------------------------------------------------------

const PATTERN = 'pattern';
const KINDS = ['builds', 'reviews', 'blind reviews', 'sessions that a person started'];
const kindOf = ({ started: { how, what } }) => KINDS[['pass1', 'plain', 'outsider'].includes(what) ? 2 : how !== 'spawned' ? 3 : what === 'build' ? 0 : 1];
const PER_READER = 20;
// Measured in one trial: the tokens of one reader, and those of the grouper and the checker together.
const COST = { reader: 115000, others: 313000 };
// Each stage, with the file that shows that the stage before it passed, and the files that it writes new.
const STAGES = {
  notes: { needs: 'run.json', writes: ['notes.json', 'known.json', 'issues.txt', 'to-check.json'] },
  patterns: { needs: 'notes.json', writes: ['issues.txt', 'to-check.json'] },
  verdicts: { needs: 'to-check.json', writes: [] },
};
const SETTLED = 'settled.json';

function readJson(file) {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) { return fail(1, `this file cannot be read: ${file} (${e.code ?? 'it does not parse'})`); }
}
const writeJson = (file, value) => replaceFile(file, JSON.stringify(value, null, 1) + '\n');

// One session of each kind in turn, the newest first, until the limit.
function pickSessions(real, limit) {
  const ended = (d) => Date.parse(d.to) || 0;
  const waiting = KINDS.map((kind) => real.filter((d) => kindOf(d) === kind).sort((a, b) => ended(b) - ended(a))); const picked = KINDS.map(() => []);
  for (let left = Math.min(limit, real.length), i = 0; left; i = (i + 1) % KINDS.length) if (waiting[i].length) { picked[i].push(waiting[i].shift()); left--; }
  return picked;
}

function preparePatterns(out, limit) {
  const name = sweepsIn(out).at(-1); if (!name) fail(2, `no sweep in ${out}. Run /audit-toolkit:sweep first`);
  const dir = path.join(out, name); const { days } = storedSweep(dir); const digests = path.join(dir, 'digests');
  const real = fs.readdirSync(digests).sort().map((file) => ({ ...readJson(path.join(digests, file)), file })).filter((d) => d.class === 'real');
  if (real.length < 2) fail(2, `a pattern needs two real sessions, and the newest sweep has ${real.length}: ${dir}`);
  const picked = pickSessions(real, limit); const all = picked.flat();
  // Dealt kind by kind, so that each list has a mix of them.
  const lists = Array.from({ length: Math.ceil(all.length / PER_READER) }, () => []);
  all.forEach((d, i) => lists[i % lists.length].push({ file: d.file, session: d.session, from: d.from === 'unknown' ? null : d.from }));
  const kinds = KINDS.map((kind, i) => ({ kind, picked: picked[i].length, real: real.filter((d) => kindOf(d) === kind).length }));

  const at = (file) => path.join(dir, 'patterns', file);
  fs.rmSync(at(''), { recursive: true, force: true }); fs.mkdirSync(at(''), { mode: 0o700 });
  lists.forEach((list, i) => fs.writeFileSync(at(`list-${i + 1}.txt`), list.map((d) => `${path.join(digests, d.file)}\n`).join(''), { mode: 0o600 }));
  writeJson(at('run.json'), { days, kinds, lists });
  console.log(`Sweep: ${sweptOn(name)}, ${periodOf(days)}.`);
  console.log(`Sessions: ${all.length} of ${real.length} real ones (${readOf(kinds)}).`);
  console.log(`Readers: ${lists.length}`);
  console.log(`Estimated tokens: ${lists.length * COST.reader + COST.others}, an estimate from one trial.`);
  lists.forEach((list, i) => console.log(`Reader ${i + 1}: reads ${at(`list-${i + 1}.txt`)} and writes ${at(`notes-${i + 1}.json`)}`));
}
const sweptOn = (name) => `${name.slice(0, 10)} ${name.slice(11, 16).replace('-', ':')} UTC`;
const periodOf = (days) => `the last ${days} day${days === 1 ? '' : 's'}`;
const readOf = (kinds) => kinds.map((k) => `${k.picked} of ${k.real} ${k.kind}`).join(', ');

const isText = (v) => typeof v === 'string' && !!v.trim();
const BASES = ['measured', 'inferred'];
function agentRows(file, wrong) {
  let text; try { text = fs.readFileSync(file, 'utf8'); } catch (e) { if (e.code !== 'ENOENT') throw e; wrong.push(`${path.basename(file)}: the file is missing`); return []; }
  let rows; try { rows = JSON.parse(text); } catch { wrong.push(`${path.basename(file)}: it does not parse`); return []; }
  if (!Array.isArray(rows)) { wrong.push(`${path.basename(file)}: it is not a JSON array`); return []; }
  return rows;
}
function stopOn(wrong, folder) {
  if (wrong.length) fail(4, `no report was written, because of the files in ${folder}\n${wrong.map((w) => `  ${w}`).join('\n')}`);
}

// An agent copies a quote from a JSON file, with or without its escapes, and can change its spaces and marks.
const lettersOf = (text) => text.replace(/\\[nrt]/g, '').replace(/[^\p{L}\p{N}]+/gu, '');
function quoteFinder(digests) {
  const read = new Map();
  return (file, words) => {
    if (!read.has(file)) read.set(file, lettersOf(fs.readFileSync(path.join(digests, file), 'utf8')));
    const letters = lettersOf(words); return [...letters].length >= 10 && read.get(file).includes(letters);
  };
}

function checkPatterns(out, stage, given) {
  const folder = path.basename(path.resolve(given)); const dir = path.join(out, folder); const at = (file) => path.join(dir, 'patterns', file);
  if (!sweepsIn(out).includes(folder) || !isFolder(given, dir) || !fs.existsSync(at('run.json'))) fail(2, `not the folder of a sweep with a prepared run of patterns: ${given}`);
  const { needs, writes } = STAGES[stage];
  if (!fs.existsSync(at(needs))) fail(2, `the stage before ${stage} has not passed: ${given}`);
  const place = { folder, dir, at, history: readHistory(path.join(out, 'history.json')), historyFile: path.join(out, 'history.json'), keyFile: path.join(out, 'key.json') };
  // The history has this run already, so each mark and each count stays.
  if (fs.existsSync(at(SETTLED))) { writePatterns(place); return; }
  for (const file of writes) fs.rmSync(at(file), { force: true });
  ({ notes: checkNotes, patterns: checkGroups, verdicts: checkVerdicts })[stage](place, readJson(at('run.json')));
}

function checkNotes({ dir, at, history }, run) {
  const wrong = []; const kept = []; let dropped = 0; const isIn = quoteFinder(path.join(dir, 'digests'));
  run.lists.forEach((list, i) => {
    const name = `notes-${i + 1}.json`; const before = wrong.length; const rows = agentRows(at(name), wrong); if (wrong.length > before) return;
    const seen = new Set();
    rows.forEach((r, j) => {
      const file = isText(r?.file) ? r.file : `entry ${j + 1}`; const no = (why) => wrong.push(`${name}, ${file}: ${why}`);
      if (!list.some((d) => d.file === file)) { no(`it is not in list-${i + 1}.txt`); return; }
      if (seen.has(file)) no('it has two objects'); seen.add(file);
      if (!Array.isArray(r.notes) || !r.notes.every((x) => isText(x?.what) && isText(x.quote))) { no('notes is not a list in which each note has what and quote'); return; }
      const notes = r.notes.filter((x) => isIn(file, x.quote)).map(({ what, quote: words }) => ({ file, what, quote: words }));
      dropped += r.notes.length - notes.length; kept.push(...notes);
    });
    for (const { file } of list) if (!seen.has(file)) wrong.push(`${name}, ${file}: the session has no object`);
  });
  stopOn(wrong, at(''));
  const known = new Map(storedSweep(dir).problems.map(({ id, detector, key }) => [id, { id, detector, key, status: 'no ruling yet' }]));
  for (const [id, { detector, key, status, cause }] of Object.entries(history.problems)) known.set(id, { id, detector, key, status, cause });
  writeJson(at('known.json'), [...known.values()]);
  writeJson(at('notes.json'), { dropped, notes: kept });
  console.log(`Notes: ${kept.length} kept, ${dropped} dropped because their quote is not in the digest.`);
  console.log(`Next: the grouper reads ${at('notes.json')} and ${at('known.json')}, and writes ${at('patterns.json')}`);
}

// In the plugin cache, each version of a plugin has a folder, and old versions can stay. Elsewhere the plugins stand
// beside this one.
function installedPlugins() {
  const isVersion = (name) => /^\d+\.\d+\.\d+/.test(name);
  const own = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..'); const cached = isVersion(path.basename(own));
  const base = path.resolve(own, cached ? '../..' : '..');
  return PLUGINS.map((plugin) => {
    const folder = path.join(base, plugin); if (!fs.existsSync(folder)) return { plugin };
    if (!cached) return { plugin, folder, version: readJson(path.join(folder, '.claude-plugin', 'plugin.json')).version };
    const version = fs.readdirSync(folder).filter(isVersion).sort(attempts.compare).at(-1);
    return version ? { plugin, folder: path.join(folder, version), version } : { plugin };
  });
}

// No word of a session is in this call, so the agent searches a file and not GitHub.
function issueLines() {
  try {
    return JSON.parse(execFileSync('gh', ['issue', 'list', '--repo', 'manoldonev/second-shift', '--state', 'all', '--limit', '5000', '--json', 'number,title,state,body'],
      { encoding: 'utf8', timeout: 60000, maxBuffer: 2 ** 28, stdio: ['ignore', 'pipe', 'ignore'] }))
      .map(({ number, state, title, body }) => `#${number} ${state} ${title} | ${(body ?? '').slice(0, 500)}`.replace(/\s+/g, ' ') + '\n').join('');
  } catch { return null; }
}

function checkGroups(place, run) {
  const { dir, at, history } = place; const wrong = []; const isIn = quoteFinder(path.join(dir, 'digests'));
  const sessions = new Map(run.lists.flat().map((d) => [d.file, d])); const known = new Map(readJson(at('known.json')).map((k) => [k.id, k]));
  const seen = new Set(); let dropped = 0; const patterns = []; const few = []; const same = []; const quiet = [];
  agentRows(at('patterns.json'), wrong).forEach((p, i) => {
    const name = isText(p?.name) ? p.name.trim() : ''; const no = (why) => wrong.push(`patterns.json, ${name || `entry ${i + 1}`}: ${why}`);
    for (const field of ['name', 'what', 'cause', 'fix']) if (!isText(p?.[field])) no(`${field} is empty`);
    if (!BASES.includes(p?.basis)) no(`basis is not ${BASES.join(' or ')}`);
    if (!Array.isArray(p?.sessions) || !p.sessions.every((s) => isText(s?.file) && isText(s.quote))) { no('sessions is not a list in which each one has file and quote'); return; }
    const strange = p.sessions.filter((s) => !sessions.has(s.file)); for (const { file } of strange) no(`${file} is in no list of a reader`);
    if (p.known != null && !known.has(p.known)) no(`known names no problem of known.json: ${p.known}`);
    const id = p.known ?? idOf([PATTERN, hidePaths(hideSecrets(name))]);
    if (seen.has(name) || seen.has(id)) no('another pattern has the same name or is the same known problem'); seen.add(name).add(id);
    if (strange.length || wrong.length) return;

    const cited = new Map();
    for (const { file, quote: words } of p.sessions) {
      const { session, from } = sessions.get(file);
      if (!isIn(file, words)) dropped++; else if (!cited.has(session)) cited.set(session, { file: path.join(dir, 'digests', file), session, from, quote: words });
    }
    if (known.has(id) && known.get(id).detector !== PATTERN) { same.push({ name, id }); return; }
    const old = Object.hasOwn(history.problems, id) ? structuredClone(history.problems[id]) : null; const list = [...cited.values()];
    if (list.length < (old ? 1 : 2)) { few.push(name); return; }
    const mark = !old ? 'new' : cameBack(old, list.map((s) => ({ time: Date.parse(s.from) }))) ? 'back' : 'seen before';
    if (mark === 'seen before' && old.status !== 'open') quiet.push({ id, sessions: list });
    else patterns.push({ id, mark, name, what: p.what, cause: p.cause, basis: p.basis, fix: p.fix, sessions: list });
  });
  stopOn(wrong, at(''));
  const issueList = issueLines(); if (issueList !== null) fs.writeFileSync(at('issues.txt'), issueList, { mode: 0o600 });
  const installed = installedPlugins();
  const toCheck = {
    plugins: installed.filter((p) => p.folder), missing: installed.filter((p) => !p.folder).map((p) => p.plugin), issues: issueList === null ? null : at('issues.txt'),
    patterns, forReport: { quiet, few, same, dropped: { notes: readJson(at('notes.json')).dropped, citations: dropped } },
  };
  writeJson(at('to-check.json'), toCheck);
  if (!patterns.length) { settlePatterns(place, run, toCheck, []); return; }
  console.log(`Patterns to check: ${patterns.length}.${issueList === null ? ' The issues of second-shift could not be read.' : ''}`);
  console.log(`Next: the checker reads ${at('to-check.json')} and the files and folders that it names, and writes ${at('verdicts.json')}`);
}

function checkVerdicts(place, run) {
  const { at } = place; const wrong = []; const toCheck = readJson(at('to-check.json')); const verdicts = agentRows(at('verdicts.json'), wrong);
  const ids = toCheck.patterns.map((p) => p.id); const seen = new Set();
  verdicts.forEach((v, i) => {
    const id = isText(v?.pattern) ? v.pattern : `entry ${i + 1}`; const no = (why) => wrong.push(`verdicts.json, ${id}: ${why}`);
    if (!ids.includes(id)) no('no such pattern in to-check.json');
    if (seen.has(id)) no('it has two verdicts'); seen.add(id);
    for (const [field, values] of [['holds', ['yes', 'partly', 'no']], ['basis', BASES], ['status', ['open', 'expected', 'fixed']]]) if (!values.includes(v?.[field])) no(`${field} is not one of ${values.join(', ')}`);
    for (const field of ['why', 'cause']) if (!isText(v?.[field])) no(`${field} is empty`);
    if (v?.issue != null && !(Number.isSafeInteger(v.issue) && v.issue > 0)) no('issue is not the number of an issue');
  });
  for (const { id, name } of toCheck.patterns) if (!seen.has(id)) wrong.push(`verdicts.json, ${id}: the pattern has no verdict (${name})`);
  stopOn(wrong, at(''));
  settlePatterns(place, run, toCheck, verdicts);
}

function proofStands(proof, plugins) {
  const [, plugin, file, line] = /^([\w-]+)\/(.+):([1-9]\d*)$/.exec(typeof proof === 'string' ? proof : '') ?? [];
  const folder = plugins.find((p) => p.plugin === plugin)?.folder; if (!folder || !within(path.resolve(folder, file), folder)) return false;
  try { return Number(line) <= fs.readFileSync(path.resolve(folder, file), 'utf8').replace(/\n$/, '').split('\n').length; } catch { return false; }
}

// Puts the run in the history once. What the report needs and the history does not hold goes to the settled file.
function settlePatterns(place, run, { plugins, missing, issues: issueFile, patterns, forReport }, verdicts) {
  const { folder, dir, at, history, historyFile, keyFile } = place; const known = history.problems; const now = new Date().toISOString();
  const texts = []; eachString([patterns, verdicts, forReport], (t) => texts.push(t));
  const standIns = new StandIns(keyFile); standIns.useShown(storedSweep(dir).names); const forHistory = historyMasker(standIns, texts, []);
  const mask = masker(standIns, texts.join('\n'), new Set(standIns.ticketKeys), []);
  const cite = (k, list) => {
    const added = list.filter((s) => !Object.hasOwn(k.hits, s.session));
    k.sweeps[folder] ??= { found: list.length, new: added.length };
    for (const { session, from } of added) k.hits[session] = from;
  };

  const rows = []; const refuted = [];
  for (const p of patterns) {
    const v = verdicts.find((x) => x.pattern === p.id);
    if (v.holds === 'no') { refuted.push(mask(p.name)); continue; }
    const k = (known[p.id] ??= { detector: PATTERN, key: forHistory(p.name), sweeps: {}, hits: {} }); cite(k, p.sessions);
    const proven = proofStands(v.proof, plugins); const status = proven ? v.status : 'open';
    if (status === 'fixed') k.fixedAt = now; else delete k.fixedAt;
    if (v.issue != null) k.issue = v.issue;
    // Only an issue that the user names in a ruling counts as named, see cameBack.
    Object.assign(k, { status, basis: v.basis, issueNamed: false, cause: forHistory(v.cause.trim()), ruledIn: folder, ruledAt: now });
    rows.push({ id: p.id, mark: p.mark, name: mask(p.name), what: mask(p.what), cause: mask(v.cause), basis: v.basis, fix: mask(p.fix), quote: mask(p.sessions[0].quote), sessions: p.sessions.map((s) => s.session),
      proof: proven ? v.proof : v.proof != null || v.status !== 'open' ? 'not found. Without it the pattern counts as open' : 'none', holds: v.holds === 'partly' ? `partly: ${mask(v.why)}` : 'yes' });
  }
  for (const { id, sessions } of forReport.quiet) { cameBack(known[id], []); cite(known[id], sessions); }
  standIns.save();
  replaceFile(historyFile, JSON.stringify(history, null, 1) + '\n');
  writeJson(at(SETTLED), {
    days: run.days, kinds: run.kinds, plugins: plugins.map((p) => `${p.plugin} ${p.version}`), missing, issuesRead: issueFile !== null, dropped: forReport.dropped,
    rows, refuted, few: forReport.few.map(mask), same: forReport.same.map(({ id, name }) => `${mask(name)} (${id})`), quiet: forReport.quiet.map((q) => q.id),
  });
  writePatterns(place);
}

const MARKS = ['back', 'new', 'seen before'];
function writePatterns({ folder, dir, at, history: { problems: known } }) {
  const s = readJson(at(SETTLED)); const listed = (names) => (names.length ? names.map(cell).join('; ') : 'none');
  const issue = (k) => (k.issue ? `#${k.issue} ${issueOf(k.issue).says}` : s.issuesRead ? 'none found' : 'not searched');
  const rows = (...statuses) => s.rows.filter((r) => statuses.includes(known[r.id].status)).sort((a, b) => MARKS.indexOf(a.mark) - MARKS.indexOf(b.mark));
  const tableOf = (list) => (list.length ? table(['Pattern', 'Name', 'What', 'Mark', 'Status', 'Holds', 'Cause', 'Basis', 'Fix', 'Quote', 'Sessions', 'Proof', 'Issue'],
    list.map((r) => [r.id, r.name, r.what, r.mark, known[r.id].status, r.holds, r.cause, r.basis, r.fix, r.quote, pointers(r.sessions), r.proof, issue(known[r.id])])) : 'None to list.');
  const again = STATUSES.map((status) => `${s.quiet.filter((id) => known[id].status === status).length} ${status}`).join(', ');
  const file = path.join(dir, 'patterns.md');
  fs.writeFileSync(file, [`# second-shift patterns, from the sweep of ${sweptOn(folder)}`, '',
    'Agents read a part of the sessions, so a pattern that is not here can still exist. A session is named by its id, and its digest is `digests/<session id>.json`, beside this report.', '', '## Coverage', '',
    `- Period: ${periodOf(s.days)} before the sweep.`,
    `- Sessions read: ${readOf(s.kinds)}. Only real sessions are read.`,
    `- Installed plugins that were read: ${listed(s.plugins)}. Not installed: ${listed(s.missing)}.`,
    `- Issues of second-shift: ${s.issuesRead ? 'read' : 'they could not be read, so no pattern was compared with them'}.`,
    `- Dropped, because the quote is not in the digest: ${s.dropped.notes} notes of the readers, ${s.dropped.citations} citations of patterns.`, '',
    '## Open patterns', '', tableOf(rows('open', 'ticketed')), '', '## Fixed, or as designed', '', tableOf(rows('fixed', 'expected')), '', '## Not in the tables', '',
    `- Refuted by the last agent: ${listed(s.refuted)}.`,
    `- Dropped, because too few sessions show them: ${listed(s.few)}.`,
    `- Already found by a detector: ${listed(s.same)}.`,
    `- Ruled as noise since: ${listed(rows('noise').map((r) => r.name))}.`,
    `- Known patterns that these sessions show again, with their last ruling: ${again}.`, ''].join('\n'), { mode: 0o600 });
  console.log(`Report: ${file}`);
}

// ---- main ----------------------------------------------------------------------------------------------------

function agentsUnder(dir, unreadable, id) {
  let entries;
  try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { if (e.code !== 'ENOENT') unreadable.push(`${id} subagents`); return []; }
  return entries.sort((a, b) => (a.name < b.name ? -1 : 1)).flatMap((e) => (e.isDirectory() ? agentsUnder(path.join(dir, e.name), unreadable, id)
    : /^agent-.+\.jsonl$/.test(e.name) ? [[path.join(dir, e.name), e.name.slice(6, -6)]] : []));
}

function main() {
  const args = process.argv.slice(2);
  const claude = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude');
  const out = path.join(claude, 'second-shift', 'sweeps');
  if (args[0] === 'report' && args.length === 2) { report(out, args[1]); return; }
  if (args[0] === 'patterns' && args.length < 3 && /^(?:[2-9]|[1-9]\d|100)$/.test(args[1] ?? 100)) { preparePatterns(out, Number(args[1] ?? 100)); return; }
  if (args[0] === 'patterns' && args[1] === 'check' && args.length === 4 && Object.hasOwn(STAGES, args[2])) { checkPatterns(out, args[2], args[3]); return; }
  if (args.length > 1 || (args.length && !/^[1-9]\d{0,4}$/.test(args[0]))) {
    fail(2, `usage: sweep [days], where days is a whole number from 1 to 99999 (default 7), or sweep report <folder of the newest sweep>, or sweep patterns [sessions], where sessions is a whole number from 2 to 100 (default 100), or sweep patterns check <${Object.keys(STAGES).join('|')}> <sweep folder>`);
  }
  const days = Number(args[0] ?? 7);
  const projects = path.join(claude, 'projects');
  let folders;
  try { folders = fs.readdirSync(projects).sort(); } catch (e) { fail(3, `no transcript directory that can be read at ${projects} (${e.code})`); }

  const now = new Date(); const since = now.getTime() - days * DAY;
  const c = { now, days, scanned: 0, sessions: 0, older: 0, sweepOnly: 0, broken: 0, brokenIn: 0, unreadable: [] };
  const standIns = new StandIns(path.join(out, 'key.json'));
  const history = readHistory(path.join(out, 'history.json'));
  const matched = []; const repos = new Set(); const keys = new Set();
  swept = tilde(path.resolve(claude));
  for (const folder of folders) {
    let files;
    try { files = fs.readdirSync(path.join(projects, folder)).sort(); } catch (e) { if (e.code !== 'ENOTDIR') c.unreadable.push('one project folder'); continue; }
    for (const f of files) {
      if (!f.endsWith('.jsonl') || f.startsWith('agent-')) continue;
      const id = f.slice(0, -6); const file = path.join(projects, folder, f);
      const agents = agentsUnder(path.join(projects, folder, id, 'subagents'), c.unreadable, id);
      let touched;
      try { touched = Math.max(...[file, ...agents.map((a) => a[0])].map((p) => fs.statSync(p).mtimeMs)); } catch { c.unreadable.push(id); continue; }
      // A transcript only grows, so its last line is never younger than the file.
      if (touched < since) { c.older++; continue; }
      const s = readSession(id, file, agents, c.unreadable);
      if ((s.to ?? touched) < since) { c.older++; continue; }
      c.sessions++; c.scanned += s.read;
      if (s.broken) { c.broken += s.broken; c.brokenIn++; }
      for (const repo of s.repos) repos.add(repo);
      if (s.repo !== 'second-shift') for (const key of s.keys) keys.add(key);
      if (!s.started) continue;
      if (s.started.how !== 'spawned' && !s.blind && s.skills.every((x) => OWN_SKILL.test(x.skill))) { c.sweepOnly++; continue; }
      inspect(s); matched.push(s);
    }
  }
  const consumers = consumerNames(repos);
  for (const s of matched) findConsumers(s, consumers, keys);
  findRepeats(matched); Object.assign(c, findRounds(matched));

  const digests = matched.map((s) => digestOf(s, standIns));
  const first = readFirst(digests);
  const problems = problemsOf(matched, standIns).map((p) => {
    const known = Object.hasOwn(history.problems, p.id) ? history.problems[p.id] : null;
    const mark = !known ? 'new' : cameBack(known, p.hits) ? 'back' : 'seen before';
    const needs = !known ? 'no ruling yet' : mark === 'back' ? 'back after it was fixed'
      : hasNewHit(p, known) ? `a new hit since it was ruled ${known.status}${known.issue ? ` with issue ${known.issue}` : ''}`
        : ['expected', 'noise'].includes(known.status) && hasGrown(known, p.hits, days, history) ? `more hits than when it was ruled ${known.status}` : null;
    return { ...p, ...datesOf(p.hits, known), mark, needs, examples: needs ? examplesOf(p, known) : [] };
  });
  const candidates = problems.filter((p) => p.needs).map((p) => {
    const real = p.hits.filter((h) => h.real).length;
    return { problem: p.id, detector: p.detector, ...(p.severity && { severity: p.severity }), key: p.key, mark: p.mark, needs: p.needs, real, benchmark: p.hits.length - real,
      firstDate: p.firstDate, lastDate: p.lastDate, versions: p.versions,
      ...(p.totals && { totals: p.totals }), examples: p.examples.map((h) => exampleOf(h, standIns)) };
  });
  const sweep = { days, names: standIns.shown, ...frameOf(digests, c, first), problems: problems.map(({ examples, firstDate, lastDate, ...p }) => ({ ...p, hits: p.hits.map(({ at, time, real }) => ({ at, time, real })) })) };
  const forSession = `{\n"version": ${FORMAT},\n"candidates": ${JSON.stringify(candidates, null, 1)},\n`;
  const dir = path.join(out, now.toISOString().replace(/[:.]/g, '-'));
  fs.mkdirSync(path.join(dir, 'digests'), { recursive: true, mode: 0o700 });
  standIns.save();
  fs.writeFileSync(path.join(dir, 'candidates.json'), `${forSession}"forReport": ${JSON.stringify(sweep)}\n}\n`, { mode: 0o600 });
  const used = new Map();
  // Two project folders can hold a transcript with one session id.
  const fileOf = new Map(digests.map((d) => {
    const n = (used.get(d.session) ?? 0) + 1; used.set(d.session, n);
    return [d, path.join(dir, 'digests', `${d.session}${n > 1 ? `-${n}` : ''}.json`)];
  }));
  for (const [d, file] of fileOf) fs.writeFileSync(file, JSON.stringify(d, null, 2) + '\n', { mode: 0o600 });

  if (candidates.length) {
    console.log(`Candidates: ${path.join(dir, 'candidates.json')}`);
    console.log(`Problems that need a ruling: ${candidates.length}, in lines 1 to ${forSession.split('\n').length - 1} of that file. No report is written yet.`);
  } else writeReport(out, dir, sweep, [], history, standIns);
  console.log(digests.length ? `Sessions matched: ${digests.length}. Digests to read first:` : 'No session in this period ran a second-shift skill.');
  for (const d of first.flatMap(([, list]) => list)) console.log(fileOf.get(d));
}

const sweepsIn = (out) => (fs.existsSync(out) ? fs.readdirSync(out).filter((n) => /^\d{4}-\d\d-\d\dT[\d-]+Z$/.test(n)).sort() : []);
const isFolder = (given, dir) => fs.existsSync(given) && fs.realpathSync(given) === fs.realpathSync(dir);
function storedSweep(dir) {
  const file = path.join(dir, 'candidates.json');
  let stored; try { stored = JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) { fail(1, `the candidates cannot be read: ${file} (${e.code ?? 'they do not parse'})`); }
  if (stored?.version !== FORMAT) fail(1, `the candidates are from another version of the sweep: ${file}`);
  return stored.forReport;
}
function report(out, given) {
  const sweeps = sweepsIn(out);
  const dir = sweeps.length ? path.join(out, sweeps.at(-1)) : null;
  if (!dir || !isFolder(given, dir)) fail(2, `not the folder of the newest sweep${dir ? `, which is ${dir}` : ''}: ${given}`);
  const sweep = storedSweep(dir);
  const standIns = new StandIns(path.join(out, 'key.json')); standIns.useShown(sweep.names); const history = readHistory(path.join(out, 'history.json'));
  writeReport(out, dir, sweep, rulingsIn(dir, sweep, history), history, standIns);
}

try { main(); } catch (e) { fail(1, e.message); }
