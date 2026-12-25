#!/usr/bin/env node
// sweep.mjs — reads the session transcripts of one Claude directory, and writes one masked digest for each
// session that ran second-shift, the problems that need a ruling, and one report.
//
// Usage: node sweep.mjs [days]                   sweeps the period, 7 days by default
//        node sweep.mjs report <sweep folder>    checks rulings.json in the newest sweep folder and writes the report
//
// Reads  ${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<project>/<session>.jsonl and <session>/subagents/**/agent-*.jsonl,
// and the state of issues of second-shift through `gh issue view`.
// Writes ${CLAUDE_CONFIG_DIR:-~/.claude}/second-shift/sweeps/ and nothing else:
//   key.json                          stand-in -> real name, the only file with a real name in it
//   history.json                      every problem seen, with its ruling and the pointers of its hits
//   <time>/candidates.json
//   <time>/rulings.json               written by the session, only read here
//   <time>/report.md                  by the first form only when no problem needs a ruling
//   <time>/digests/<session>.json
//
// Exit 0 = success, also when no session matched. 1 = a needed file could not be read, parsed or written. 2 = a wrong
// argument, or a folder that is not the newest sweep. 3 = no transcript directory. 4 = a ruling is missing or not valid.
// On 2, 3 and 4 no report and no history is written.
//
// Claude Code calls the line format internal (code.claude.com/docs/en/sessions), so a field that is missing reads
// `unknown` and a line that does not parse is counted.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const PLUGINS = ['dev-pipeline', 'review-toolkit', 'intake-toolkit', 'design-toolkit', 'audit-toolkit', 'second-shift'];
const SWEEP_SKILL = 'audit-toolkit:sweep';
// The first sentence of pass-1-review.md and of plain-review.md, for a blind review that has no session name.
const BLIND_OPENINGS = {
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

// A name in this list, or one shorter than three characters, is masked only in a path, a link or an owner/repo form.
const COMMON = new Set(`actions admin agent agents android anthropics api apis app apps assets auth backend base bench bin blog board bot
build cache ci claude claude-code cli client cloud code common config console core dashboard data demo dev dir docs desktop design doctor engine example examples
extension files folder frontend git github gitlab go home host infra intake internal ios java jest job jobs kit lib libs library
local log logs main mcp mobile model models module modules my-app name next node onboard org owner packages page pages pipeline platform
playground plugin private product products project projects prototype public python react release repo repos repository
review root run sandbox scripts sdk server service services shakedown shared shop site source staging starter storage store
sweep swift template templates temp test testing tests tmp tool toolkit tools tree types ui user users utils var vite vue web website
work worker workspace workspaces your-org your-repo blind blind-out checkout pass1-1 runs tree
archive blame branches browse commits compare contents discussions edit graphs heads history labels license merge_requests milestone
milestones network new pipelines projects pull-requests pulls raw readme readme.md refs scm security settings stargazers tags wiki wikis
about features login marketplace notifications orgs search sponsors topics`.split(/\s+/));
// What this sweep writes for a name. A session that reads an earlier digest holds them.
const STAND_IN = /^(?:repo|org|ticket)-\d+$/;
const NOT_KEYS = /^(?:AC|ADR|CVE|ISO|OR|RFC|SHA|UTF)-/;
// Parts of the names that run.sh gives its sessions and folders, such as second-shift-42 and pass1-1.
const LANE_PARTS = /^(?:BUILD|REVIEW|PLAIN|PASS1?|SHIFT)-/;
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
  ['token', new RegExp(`()(?:${[
    'gh[pousr]_[A-Za-z0-9]{16,}', 'github_pat_\\w{20,}', 'gl(?:pat|dt|rt|ptt)-[\\w-]{16,}', 'sk-[\\w-]{16,}', '[sr]k_(?:live|test)_\\w{10,}',
    'whsec_\\w{16,}', 'xox[a-z]-[\\w-]{10,}', 'xapp-[\\w-]{10,}', 'hooks\\.slack\\.com/services/[\\w/]+', '(?:AKIA|ASIA)[0-9A-Z]{16}',
    'AIza[\\w-]{30,}', 'ya29\\.[\\w-]+', 'npm_[A-Za-z0-9]{20,}', 'pypi-[\\w-]{16,}', 'hf_[A-Za-z0-9]{20,}', 'figd_[\\w-]{16,}',
    'ATATT[\\w=-]{16,}', 'dop_v1_[0-9a-f]{20,}', 'SG\\.[\\w-]{16,}\\.[\\w-]{16,}', 'eyJ[\\w-]{8,}\\.[\\w-]{8,}\\.[\\w-]*',
  ].join('|')})`, 'g')],
  ['email', /()(?<![\w.+%-])(?!git@)[\w.+%-]+@(?:[\w-]+\.)+[A-Za-z]{2,}/g],
];

const names = new Map(); // lower-case name -> { name, kind }
// Returns the name that a stand-in is kept for, or null when the name is not masked.
function register(raw, kind) {
  const name = String(raw ?? '').replace(/\.git$/i, '').replace(/[.]+$/, '').replace(/-worktrees$/, '');
  const k = name.toLowerCase();
  if (!name || PUBLIC.has(k) || STAND_IN.test(name) || (kind === 'org' && /^(?:\.|\d+$)/.test(name))) return null;
  if (!names.has(k)) names.set(k, { name, kind });
  return name;
}
const isCommon = (k) => k.length < 3 || /^\d+$/.test(k) || COMMON.has(k.replace(/^\./, '').replace(/\s+/g, '-'));
const isOwn = (owner, repo) => /^manoldonev$/i.test(owner) && /^second-shift(?:\.git)?$/i.test(repo);
function registerPair(owner, repo) {
  if (isOwn(owner, repo)) return;
  register(owner, 'org'); register(repo, 'repo');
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
  if (githubCom && (NOT_OWNERS.test(first) || (parts.length === 1 && GITHUB_PAGES.test(first)))) return;
  const end = parts.findIndex((p, i) => p === '-' || (i > 1 && ROUTE.test(p)));
  if (end >= 0) parts = parts.slice(0, end);
  // After the repo, these hosts have a git ref and the path of a file.
  if (/githubusercontent\.com$|^codeload\./i.test(host)) parts = parts.slice(0, 2);
  const group = first === 'groups'; if (group) parts.shift();
  const repo = github ? 1 : parts.length - 1;
  parts.forEach((p, i) => register(p, i === 0 || i < repo || group ? 'org' : 'repo'));
}

const REPO_HINT = /github|gitlab|bitbucket|git@|atlassian\.net|repos\/|--repo|-R |nameWithOwner|browse\/|issues?\/|selectedIssue|second-shift|-toolkit:|dev-pipeline:/i;
// Both host patterns find the fixed part first and then look back. One that starts with `[\w-]+` tries a long word again
// from each of its characters.
const HOST_RE = /(?:github(?:usercontent)?|gitlab|bitbucket)(?=\.)(?<=((?:[\w-]+\.)*)(?:github(?:usercontent)?|gitlab|bitbucket))(\.[\w.-]+)(?::\d+)?\/([\w.-]+(?:(?:\/|%2F)[\w.-]+)*)/gi;
const ATLASSIAN_RE = /\.atlassian\.net(?<=([\w-]+)\.atlassian\.net)/gi;
function collectNames(text, keys) {
  if (!REPO_HINT.test(text)) return;
  for (const [link, left, right, path] of text.matchAll(HOST_RE)) {
    const host = left + link.slice(0, link.indexOf(right) + right.length);
    if (NOT_CODE_HOST.test(host)) continue;
    for (const label of (left + right).split('.')) if (!HOST_LABEL.test(label)) register(label, 'org');
    registerLink(host, path);
  }
  for (const [, p] of text.matchAll(/git@[\w.-]+:(?:\d+\/)?([\w.-]+(?:\/[\w.-]+)+)/g)) registerPath(p.split('/'));
  for (const [, a, b] of text.matchAll(/(?:repos\/|"nameWithOwner":\s*")([\w.-]+)\/([\w.-]+)/g)) registerPair(a, b);
  for (const [, p] of text.matchAll(/(?:--repo[ =]|\s-R )([\w.-]+(?:\/[\w.-]+)+)/g)) registerPath(p.split('/'));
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
  return register(parts[at], 'repo') ?? parts[at].replace(/-worktrees$/, '');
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
      if (kind !== 'ticket') register(name, kind);
    }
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

// A masker for one session: `hay` is all of the session's text, so that only the names in it are searched for.
function masker(standIns, hay, known, branches) {
  const low = hay.toLowerCase();
  const keys = new Set([...known].filter((k) => low.includes(k.toLowerCase())));
  const here = [...names.keys()].filter((k) => /\s/.test(k) || low.includes(JSON.stringify(k).slice(1, -1)));
  const byFlat = new Map(here.map((k) => [flat(k), names.get(k)]));
  const plain = oneOf(here.filter((k) => !isCommon(k))); const common = oneOf(here.filter(isCommon));
  const stand = (k) => { const e = names.get(k.toLowerCase()) ?? byFlat.get(flat(k)); return standIns.get(e.name, e.kind); };
  // `shop-88` in `acme-shop-88` can be the end of a repo name, so a key after a dash waits until the names are masked.
  const keyRe = keys.size && new RegExp(`(?<![A-Za-z0-9-])(?:${oneOf([...keys])})(?![A-Za-z0-9])`, 'gi');
  const dashedKeyRe = keys.size && new RegExp(`(?<=-)(?:${oneOf([...keys])})(?![A-Za-z0-9])`, 'gi');
  const numbered = branches.filter((b) => /\d/.test(b)); const branchRe = numbered.length && new RegExp(`(?<![\\w.-])(?:${oneOf(numbered)})(?![\\w-])`, 'g');
  const TICKET = '(?:-(\\d+)(?![A-Za-z0-9]|\\.\\d))?';
  const plainRe = plain && new RegExp(`(?:(?<![A-Za-z0-9])|(?<=%2F))(${plain})(?![A-Za-z0-9])${TICKET}`, 'gi');
  // `/app:x` can be a slash command. With a folder before it, as in `code/app:x`, it is a path.
  const commonRe = common && new RegExp(`(?:(?<=[/~]|%2F)(${common})(?:-(\\d+)(?![A-Za-z0-9])|(?![\\w-]|[:.]\\w))|(?<=[\\w.~\\u0080-\\uFFFF-]/)(${common})(?=:)|(?<![\\w.-])(${common})(?=/)|(?<![A-Za-z0-9])(${common})(?=-worktrees|\\.git\\b))`, 'gi');
  return (text) => {
    // A masked piece leaves as a private-use token, so that no later rule reads a stand-in as text.
    const held = []; const hold = (s) => `\uE000${held.push(s) - 1}\uE001`;
    const ticket = (n) => hold(standIns.ticket(n));
    const maskKeys = (s, pattern = keyRe) => (pattern ? s.replace(pattern, (k) => ticket(k.toUpperCase())) : s);
    const named = (m, k, n) => hold(stand(k)) + (n ? `-${ticket(n)}` : '');
    const maskNames = (s) => {
      if (plainRe) s = s.replace(plainRe, named);
      if (commonRe) s = s.replace(commonRe, (m, a, n, b, c, d) => named(m, a ?? b ?? c ?? d, n));
      return maskKeys(s, dashedKeyRe);
    };
    let s = text.replace(/[\uE000\uE001]/g, '').replace(/manoldonev\/second-shift(?![\w-])/gi, (m) => hold(m))
      .replace(/^[ \t]*PASS(?=:)/gm, (m) => hold(m)); // a test result, not a password
    for (const [what, pattern] of SECRETS) s = s.replace(pattern, (m, keep) => keep + hold(`[masked ${what}]`));
    s = s.replace(TRANSCRIPT_FOLDER, () => hold('[folder]')).replace(/\/(?:Users|home)\/[^/\s"'`:]+/g, '~');
    if (branchRe) s = s.replace(branchRe, (b) => maskNames(maskKeys(b)).replace(/(^|[/_-])(\d+)(?=$|[/_-])/g, (m, sep, n) => sep + ticket(n)));
    s = maskKeys(s)
      .replace(GIVEN_INLINE, (m, skill, args) => `/${skill}${args.replace(BARE_NUMBER, ticket)}`)
      .replace(/(?<!&)#(\d{1,7})(?![A-Za-z0-9_])/g, (m, n) => `#${ticket(n)}`)
      .replace(/(\/(?:issues?|pulls?|merge_requests|discussions)\/)(\d+)/g, (m, p, n) => p + ticket(n))
      .replace(/(worktrees[/-]|pipeline-state\/(?:run-)?|second-shift-)(\d+)(?!\d|\.\d)/g, (m, p, n) => p + ticket(n))
      .replace(/(?<!\w)(\d+)(?=-(?:build|review|plain|pass1)-)/g, (m, n) => ticket(n));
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
const HERE_DOC = /<<(-?)\s*(?:'([^'\n]+)'|"([^"\n]+)"|\\?([\w.-]+))/y;
// The parts of a command, each a list of words, split outside quotes and here-documents. A command substitution starts a
// part of its own, and what follows it belongs to the outer part again. The parts of a substitution in double quotes
// come last, because it mostly gives an argument to the command that does the work.
function partsOf(cmd) {
  const parts = []; const quotedParts = []; const outer = []; let docs = [];
  let words; let word = null; let q = ''; let into = parts; let ticked = false;
  const add = (s) => { word = (word ?? '') + s; };
  const push = () => { if (word !== null) words.push(word); word = null; };
  const begin = () => { words = []; into?.push(words); };
  const enter = (list, tick = false) => { outer.push([words, word ?? '', q, into, ticked]); word = null; q = ''; into = list; ticked = tick; begin(); };
  const leave = () => { push(); [words, word, q, into, ticked] = outer.pop(); };
  const substitutes = () => (q === '"' && into === parts ? quotedParts : into);
  begin();
  for (let i = 0; i < cmd.length; i++) {
    const c = cmd[i];
    if (c === '\\' && q !== "'") { i++; if (cmd[i] !== '\n') add(cmd[i] ?? ''); }
    else if (q !== "'" && cmd.startsWith('$((', i)) { const end = cmd.indexOf('))', i); add('$(())'); i = end < 0 ? cmd.length : end + 1; }
    else if (q !== "'" && cmd.startsWith('$(', i)) { i++; enter(substitutes()); }
    else if (q !== "'" && c === '`') { if (ticked) leave(); else enter(substitutes(), true); }
    else if (q) { if (c === q) q = ''; else add(c); }
    else if (c === '"' || c === "'") { q = c; add(''); }
    else if (c === '#' && word === null) { while (i + 1 < cmd.length && cmd[i + 1] !== '\n') i++; }
    else if (cmd.startsWith('<<<', i)) { add('<<<'); i += 2; }
    else if (cmd.startsWith('<<', i)) {
      HERE_DOC.lastIndex = i; const doc = HERE_DOC.exec(cmd);
      if (doc) { docs.push([doc[1] ? '\\t*' : '', doc[2] ?? doc[3] ?? doc[4]]); i += doc[0].length - 1; } else add(c);
    }
    else if (c === '(' && word?.endsWith('=')) enter(null);
    else if (c === '(' && word === null) begin();
    else if (c === ')' && outer.length) leave();
    else if (c === ')' && word?.includes('(')) add(c);
    else if (c === '&' && (cmd[i - 1] === '>' || cmd[i + 1] === '>')) add(c);
    else if (';|&\n)'.includes(c)) {
      push(); begin();
      if (c !== '\n') continue;
      for (const [indent, tag] of docs) {
        const end = re(`^${indent}${quote(tag)}$`, 'gm'); end.lastIndex = i + 1;
        const last = end.exec(cmd); i = last ? end.lastIndex : cmd.length;
      }
      docs = [];
    }
    else if (/\s/.test(c)) push(); else add(c);
  }
  push();
  return [...parts, ...quotedParts].filter((p) => p.length);
}

// Claude Code does not say which part of a command it refused, so the part is a guess: one that a deny rule often
// names, else the first one that does work.
const OFTEN_DENIED = /^(?:rm|git (?:merge|reset|rebase|clean|branch|stash|checkout|restore|push))$/;
const NO_WORK = /^(?:cd|echo|printf|export|set|mkdir|true|:|test|\[|read|fi|for|case|esac|select|in|done|function|coproc|\[\[|\]\]|\})?$/;
// What can stand before the command of a part. `-p` is the option of `time`.
const BEFORE_COMMAND = /^(?:[A-Za-z_]\w*=.*|if|elif|while|until|time|-p|do|then|else|[!{])$/s;
function shapeOf(tool, input, reason) {
  if (tool !== 'Bash' || typeof input?.command !== 'string') return tool;
  const shapes = partsOf(input.command).map((words) => {
    while (words.length && BEFORE_COMMAND.test(words[0])) words.shift();
    const program = path.basename(words[0] ?? '');
    let sub = '';
    if (SUBCOMMANDS.test(program)) {
      for (let w = 1; w < words.length; w++) {
        if (TAKES_VALUE.test(words[w])) w++;
        else if (!words[w].startsWith('-')) { if (/^[\w:.@/-]+$/.test(words[w])) sub = ' ' + words[w]; break; }
      }
    }
    return program + sub;
  });
  return (reason.startsWith('rule:') && shapes.find((s) => OFTEN_DENIED.test(s))) || shapes.find((s) => !NO_WORK.test(s)) || shapes[0] || 'unknown';
}
const callText = (tool, input) => `${tool}: ${typeof input?.command === 'string' ? input.command : JSON.stringify(input ?? {})}`;

// A refused call is the operator's own no, or a denial by a rule, a hook or auto mode. The `source` values are those of
// the tool_decision event (code.claude.com/docs/en/monitoring-usage): user_* is a person, config and hook are not.
function refusalOf(o) {
  const decision = o.permissionDecision; const kind = o.toolDenialKind;
  if (!kind && (!decision?.decision || decision.decision === 'accept')) return null;
  const byOperator = decision?.source ? /^user/.test(decision.source) : /reject|abort|interrupt|cancel/i.test(kind ?? '');
  return { byOperator: byOperator || decision?.decision === 'cancelled', reason: decision?.reasonCode || kind || 'unknown' };
}

const SPAWNED = new RegExp(`^(\\d+|${ANY_KEY_RE})-(build|review|plain|pass1)-[A-Za-z0-9-]+$`);
// replay.py gives each run the folder <out>/runs/<case>-<arm>-<number>, and every session of the run works in or below it.
const REPLAYED = /\/runs\/[^/]+-[^/]+-\d+(?:\/|$)/;
const VERSION_PATH = re(`second-shift/(${PLUGIN_RE})/(\\d+\\.\\d+\\.\\d+)(?=/)`, 'g');

function readSession(id, main, agentFiles, unreadable) {
  const s = {
    id, name: null, cwd: null, branch: null, branches: [], keys: new Set(), claude: null, from: null, to: null, skills: [], based: {}, seen: {},
    turns: new Set(), tools: {}, agents: [], said: [], interrupts: [], errors: [], denials: [], first: null, final: null, broken: 0, read: 0,
  };
  const queued = []; let afterNo = false;
  const folders = new Map(); // each working folder -> whether a line in it names a git branch
  const addSkill = (skill, how) => { if (OURS.test(skill ?? '')) s.skills.push({ skill, how }); };
  const say = (at, kind, text) => {
    const t = text.trim(); if (!t) return;
    const i = queued.indexOf(t);
    if (i >= 0) { queued.splice(i, 1); return; }
    s.said.push({ at, kind, text: t });
  };
  const enqueue = (at, content) => {
    const t = (typeof content === 'string' ? content : textOf(content)).trim();
    if (!t || isNoise(t)) return;
    if (!FROM_OTHERS.test(t)) s.said.push({ at, kind: 'queued', text: t });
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
    for (const [n, line] of linesOf(file)) {
      const at = `${id}${agent ? ` agent ${agent}` : ''} line ${n}`;
      let o; try { o = JSON.parse(line); } catch { o = null; }
      if (!o || typeof o !== 'object') { s.broken++; continue; }
      // A resumed session can hold its earlier lines twice.
      if (o.uuid) { if (uuids.has(o.uuid)) continue; uuids.add(o.uuid); }
      const time = Date.parse(o.timestamp ?? '');
      if (time) { if (!s.from || time < s.from) s.from = time; if (!s.to || time > s.to) s.to = time; }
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
        folders.set(o.cwd, folders.get(o.cwd) || !!branch);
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
      if (o.type === 'assistant') {
        afterNo = false;
        if (o.message?.model !== '<synthetic>') turns.add(o.message?.id ?? o.uuid ?? n);
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type === 'tool_use') {
            calls.set(b.id, { name: b.name, input: b.input, message: o.message.id }); s.tools[b.name] = (s.tools[b.name] ?? 0) + 1;
            if (b.name === 'Skill') {
              addSkill(b.input?.skill, 'Skill call');
              for (const k of keysGiven(b.input?.skill, b.input?.args ?? '')) s.keys.add(k);
            }
          }
        }
        const t = textOf(content).trim(); if (t && !agent && !o.isSidechain) s.final = t;
        const called = Array.isArray(content) && content.find((b) => b?.type === 'tool_use');
        const next = t || (called && callText(called.name, called.input));
        // One message can make more calls at once, and its later calls do not answer the refusal of the first.
        if (next) waiting = waiting.filter((w) => (w.message && w.message === o.message?.id) || (w.denial.next = next, false));
      } else if (o.type === 'user') {
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type !== 'tool_result') continue;
          const call = calls.get(b.tool_use_id); const tool = call?.name ?? 'unknown';
          const text = typeof b.content === 'string' ? b.content : (b.content ?? []).map((x) => x?.text ?? '').join('\n');
          const no = refusalOf(o);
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
        s.first ??= { at, time, text: command?.text ?? t };
        if (byScript) unsay(command?.text ?? t); else say(at, command ? 'command' : 'typed', command?.text ?? t);
      }
    }
    s.read++;
    if (agent) s.agents.push({ agent, turns: turns.size });
  };

  for (const [file, agent] of [[main, null], ...agentFiles]) {
    try { readFile(file, agent); } catch { unreadable.push(`${id}${agent ? ` agent ${agent}` : ''}`); }
  }
  if (s.name) for (const k of keysNamed(s.name)) s.keys.add(k);
  s.repo = s.cwd ? repoOf(s.cwd) : null;
  // A folder below one with a git branch is a part of that repo, and its name is an ordinary word.
  const roots = [...folders].filter(([, git]) => git).map(([dir]) => dir + '/');
  for (const dir of folders.keys()) if (!roots.some((root) => dir.startsWith(root))) repoOf(dir);
  const spawned = SPAWNED.exec(s.name ?? '')?.[2];
  const opening = Object.keys(BLIND_OPENINGS).find((k) => s.first?.text.trimStart().startsWith(BLIND_OPENINGS[k]));
  s.blind = ['plain', 'pass1'].includes(spawned) || !!opening;
  s.started = spawned ? { how: 'spawned', what: spawned } : s.skills.length ? { how: s.skills[0].how, what: s.skills[0].skill }
    : opening ? { how: 'blind prompt', what: opening } : null;
  // Nobody typed the prompt of a session that a script started. A headless session can also queue it first.
  if ((spawned || opening) && s.first) {
    const i = s.said.findIndex((x) => x.at === s.first.at || x.text === s.first.text.trim());
    if (i >= 0) s.said.splice(i, 1);
  }
  s.benchmark = /^bench-/.test(s.name ?? '') || REPLAYED.test(s.cwd ?? '') || (!!s.cwd && inTemp(s.cwd)
    && !new RegExp(`/(?:second-shift-(?:\\d+|${ANY_KEY_RE})-[^/]*|plain-review-[0-9a-f]+(?:-pass-1)?)(?:/|$)`).test(s.cwd));
  s.records = s.blind ? recordFiles(s.first?.text ?? '') : [];
  return s;
}

// The words "decision record" are in every blind prompt, so only a file header of the diff counts.
function recordFiles(prompt) {
  const all = prompt.split('\n'); const from = all.indexOf('<diff>');
  let to = from < 0 ? -1 : all.indexOf('</diff>', from); if (to < 0) to = all.length;
  return all.slice(from + 1, to).filter((l) => /^diff --git .*-(?:decisions|plan)\.md"?(?:\s|$)/.test(l));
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
    name: or(s.name), branch: or(s.branch), tools: s.tools, said: list(s.said, KEEP.said), interrupts: list(s.interrupts, KEEP.other),
    toolErrors: list(s.errors, KEEP.other), denials: list(s.denials.map(({ at, tool, shape, reason, text }) => ({ at, tool, shape, reason, text })), KEEP.other),
    firstPrompt: or(s.first && headOf(s.first.text, KEEP.first)), finalText: or(s.final && headOf(s.final, KEEP.final)),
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
    findings: s.records.length ? [{ detector: BLIND, at: s.first.at, files: s.records.length }] : [],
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
const hideSecrets = (text) => SECRETS.reduce((s, [what, pattern]) => s.replace(pattern, (m, keep) => `${keep}[masked ${what}]`), text);

const realFirst = (a, b) => b.real - a.real || (b.time ?? 0) - (a.time ?? 0);
// Hits with one id are one problem. The names that a sweep knows change from sweep to sweep, so the id is made before
// they are masked. The key is only what a reader sees.
function problemsOf(sessions, standIns) {
  const raw = sessions.flatMap((s) => [
    ...(s.records.length ? [{ s, detector: BLIND, words: [s.started.what], at: s.first.at, time: s.first.time, shows: { files: s.records.join('\n') } }] : []),
    ...s.denials.map((x) => ({ s, detector: DENIAL, words: [x.reason, x.shape], at: x.at, time: x.time, shows: { call: x.call, result: x.text, next: x.next || 'none' } })),
  ]);
  const mask = historyMasker(standIns, raw.flatMap((x) => x.words), new Set(sessions.flatMap((s) => [...s.keys])));
  const problems = new Map();
  const shown = (w) => {
    const [first] = w.split(' '); const tool = SUBCOMMANDS.test(first) ? first : '';
    return tool + mask(w.slice(tool.length)).replace(/\b(?:repo|org|ticket)-\d+\b/g, '[name]');
  };
  for (const { s, detector, words, at, time, shows } of raw) {
    const key = words.map(shown).join(', ');
    const id = `p-${createHash('sha256').update(words.map((w) => hidePaths(hideSecrets(w))).join(', ')).digest('hex').slice(0, 8)}`;
    if (!problems.has(id)) problems.set(id, { id, detector, key, hits: new Map() });
    const { hits: found } = problems.get(id);
    // Two project folders can hold a transcript with one session id.
    if (!found.has(at)) found.set(at, { at, time: time || s.to, real: !s.benchmark, s, shows });
  }
  return [...problems.values()].map((p) => ({ ...p, hits: [...p.hits.values()].sort(realFirst) }))
    .sort((a, b) => b.hits.length - a.hits.length || (a.id < b.id ? -1 : 1));
}

function exampleOf({ at, s, shows }, standIns) {
  const parts = Object.entries(shows).map(([k, v]) => [k, headOf(v, KEEP.example)]);
  const mask = masker(standIns, JSON.stringify(parts), s.keys, s.branches);
  return { at, ...Object.fromEntries(parts.map(([k, v]) => [k, clip(mask(v), KEEP.example)])) };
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

// A closed issue sets the date of the fix. Returns whether a hit is later than the fix.
function cameBack(known, found) {
  if (known.issue && ['ticketed', 'fixed'].includes(known.status)) {
    const { doneAt } = issueOf(known.issue);
    if (doneAt) { known.status = 'fixed'; known.fixedAt = doneAt; }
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
    const stillFixed = k.status === 'fixed' && (k.ruledIn === folder || found.get(problem)?.mark !== 'back');
    if (status !== 'fixed') delete k.fixedAt; else if (!stillFixed) k.fixedAt = now;
    if (issue == null) delete k.issue; else k.issue = issue;
    Object.assign(k, { status, basis, cause: mask(cause.trim()), ruledIn: folder, ruledAt: now });
  }

  const rows = []; const quiet = { expected: 0, noise: 0, fixed: 0 };
  for (const id of new Set([...found.keys(), ...named])) {
    const k = known[id]; const { hits: here = [], mark: marked = 'seen before' } = found.get(id) ?? {};
    const mark = cameBack(k, here) ? 'back' : marked;
    if (!named.has(id) && mark !== 'back' && Object.hasOwn(quiet, k.status)) { quiet[k.status]++; continue; }
    const real = here.filter((h) => h.real).length;
    rows.push([id, `${k.detector}: ${k.key}`, mark, k.status, k.basis, k.cause.replace(/#?\bticket-\d+\b/g, '[ticket]'), k.ruledAt.slice(0, 10), real, here.length - real,
      k.issue ? `#${k.issue} ${issueOf(k.issue).says}` : 'none', here.slice(0, 3).map((h) => h.at).join('; ') + (here.length > 3 ? `; and ${here.length - 3} more` : '')]);
  }
  const idle = (status) => Object.entries(known).filter(([id, k]) => k.status === status && !found.has(id)).length;
  return [...sweep.head, '## Problems', '', rows.length
    ? table(['Problem', 'What', 'Mark', 'Status', 'Basis', 'Cause', 'Ruled on', 'Real', 'Benchmark', 'Issue', 'Pointers'], rows) : 'None to list.', '',
  `Known problems with a hit in this sweep that are not listed: ${Object.entries(quiet).map(([status, n]) => `${n} ${status}`).join(', ')}.`,
  `Problems with no hit in this sweep: ${idle('open')} open, ${idle('ticketed')} ticketed.`, '', ...sweep.tail].join('\n');
}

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
    `- Sessions matched: ${digests.length} (${real(digests)} real, ${digests.length - real(digests)} benchmark). Left out, because they ran only the sweep: ${c.sweepOnly}.`,
    `- Transcripts that could not be read: ${c.unreadable.length}${c.unreadable.length ? ` (${c.unreadable.join(', ')})` : ''}.`,
    `- Broken lines skipped: ${c.broken}, in ${c.brokenIn} session${c.brokenIn === 1 ? '' : 's'}. The rest of each session was read.`,
    `- Sessions with no known plugin version: ${digests.filter((d) => d.pluginVersions === 'unknown').length}.`,
    `- Blind reviews checked for a decision record: ${digests.filter((d) => ['plain', 'pass1'].includes(d.started.what)).length}.`, '',
    'Not covered: other Claude directories on this machine, and deleted transcripts. A name or a ticket key that is only in free text is not masked.',
    'A secret that no name announces and that has no known shape is not masked. A name inside a longer word, such as a repo name with a number attached, is not masked either.', '');
  if (!digests.length) return { head: out, tail: [] };

  out.push('A pointer is a session id, the agent id for a subagent, and a line. The digest of a session is `digests/<session id>.json`, beside this report.', '',
    '## Read first', '', ...first.flatMap(([title, list]) => [`### ${title}`, '', table(['Session', 'Started', 'Detector hits', 'Tool errors', 'Interrupts'],
      list.map((d) => [d.session, `${d.started.how}: ${d.started.what}`, hits(d), d.toolErrors.length, d.interrupts.length])), '']));

  const started = new Map();
  for (const d of digests) { const k = `${d.started.how}: ${d.started.what}`; started.set(k, [...(started.get(k) ?? []), d]); }
  return { head: out, tail: ['## Sessions by start', '', table(['Started', 'Real', 'Benchmark', 'Tool errors', 'Interrupts'], [...started].sort((a, b) => b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1))
    .map(([k, v]) => [k, ...split(v), v.reduce((n, d) => n + d.toolErrors.length, 0), v.reduce((n, d) => n + d.interrupts.length, 0)])), ''] };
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
  if (args.length > 1 || (args.length && !/^[1-9]\d{0,4}$/.test(args[0]))) {
    fail(2, 'usage: sweep [days], where days is a whole number from 1 to 99999 (default 7), or sweep report <folder of the newest sweep>');
  }
  const days = Number(args[0] ?? 7);
  const projects = path.join(claude, 'projects');
  let folders;
  try { folders = fs.readdirSync(projects).sort(); } catch (e) { fail(3, `no transcript directory that can be read at ${projects} (${e.code})`); }

  const now = new Date(); const since = now.getTime() - days * DAY;
  const c = { now, days, scanned: 0, sessions: 0, older: 0, sweepOnly: 0, broken: 0, brokenIn: 0, unreadable: [] };
  const standIns = new StandIns(path.join(out, 'key.json'));
  const history = readHistory(path.join(out, 'history.json'));
  const matched = [];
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
      if (!s.started) continue;
      if (s.started.how !== 'spawned' && !s.blind && s.skills.every((x) => x.skill === SWEEP_SKILL)) { c.sweepOnly++; continue; }
      matched.push(s);
    }
  }

  const digests = matched.map((s) => digestOf(s, standIns));
  const first = readFirst(digests);
  const problems = problemsOf(matched, standIns).map((p) => {
    const known = Object.hasOwn(history.problems, p.id) ? history.problems[p.id] : null;
    const mark = !known ? 'new' : cameBack(known, p.hits) ? 'back' : 'seen before';
    const needs = !known ? 'no ruling yet' : mark === 'back' ? 'back after it was fixed'
      : ['expected', 'noise'].includes(known.status) && hasGrown(known, p.hits, days, history) ? `more hits than when it was ruled ${known.status}` : null;
    return { ...p, mark, needs };
  });
  const candidates = problems.filter((p) => p.needs).map((p) => {
    const real = p.hits.filter((h) => h.real).length;
    return { problem: p.id, detector: p.detector, key: p.key, mark: p.mark, needs: p.needs, real, benchmark: p.hits.length - real, examples: p.hits.slice(0, 2).map((h) => exampleOf(h, standIns)) };
  });
  const sweep = { days, ...frameOf(digests, c, first), problems: problems.map((p) => ({ ...p, hits: p.hits.map(({ at, time, real }) => ({ at, time, real })) })) };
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

function report(out, given) {
  const sweeps = fs.existsSync(out) ? fs.readdirSync(out).filter((n) => /^\d{4}-\d\d-\d\dT[\d-]+Z$/.test(n)).sort() : [];
  const dir = sweeps.length ? path.join(out, sweeps.at(-1)) : null;
  if (!dir || !fs.existsSync(given) || fs.realpathSync(given) !== fs.realpathSync(dir)) fail(2, `not the folder of the newest sweep${dir ? `, which is ${dir}` : ''}: ${given}`);
  const file = path.join(dir, 'candidates.json');
  let stored; try { stored = JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) { fail(1, `the candidates cannot be read: ${file} (${e.code ?? 'they do not parse'})`); }
  if (stored?.version !== FORMAT) fail(1, `the candidates are from another version of the sweep: ${file}`);
  const standIns = new StandIns(path.join(out, 'key.json')); const history = readHistory(path.join(out, 'history.json'));
  writeReport(out, dir, stored.forReport, rulingsIn(dir, stored.forReport, history), history, standIns);
}

try { main(); } catch (e) { fail(1, e.message); }
