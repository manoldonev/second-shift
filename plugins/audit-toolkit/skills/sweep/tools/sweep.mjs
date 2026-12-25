#!/usr/bin/env node
// sweep.mjs — reads the session transcripts of one Claude directory, and writes one masked digest for each
// session that ran second-shift, and one report.
//
// Usage: node sweep.mjs [days]      the period, 7 days by default
//
// Reads  ${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<project>/<session>.jsonl and <session>/subagents/**/agent-*.jsonl.
// Writes ${CLAUDE_CONFIG_DIR:-~/.claude}/second-shift/sweeps/ and nothing else:
//   key.json                          stand-in -> real name, the only file with a real name in it
//   <time>/report.md
//   <time>/digests/<session>.json
//
// Exit 0 = report written, also when no session matched. 1 = a file that the sweep needs could not be read or written.
// 2 = usage. 3 = no transcript directory. On 2 and 3 nothing is written.
//
// Claude Code calls the line format internal (code.claude.com/docs/en/sessions), so a field that is missing reads
// `unknown` and a line that does not parse is counted.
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
playground plugin plugins private product products project projects prototype public python react release repo repos repository
review root run sandbox scripts sdk server service services shakedown shared shop site source src staging starter storage store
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
// Names that say nothing about the consumer.
const PUBLIC = new Set([...PLUGINS, '.claude', '.github']);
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
  for (const [, p] of text.matchAll(/git@[\w.-]+:(?:\d+\/)?([\w.-]+(?:\/[\w.-]+)+)/g)) {
    const parts = p.split('/'); registerPair(parts[0], parts.at(-1));
    for (const group of parts.slice(1, -1)) register(group, 'org');
  }
  for (const [, a, b] of text.matchAll(/(?:repos\/|--repo[ =]|\s-R |"nameWithOwner":\s*")([\w.-]+)\/([\w.-]+)/g)) registerPair(a, b);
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
  ticket(n) { return this.get(/^\d+$/.test(n) ? `#${n}` : n, 'ticket'); }
  save() {
    const tmp = `${this.file}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.byStandIn, null, 2) + '\n', { mode: 0o600 });
    fs.renameSync(tmp, this.file);
  }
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
    let s = text.replace(/[\uE000\uE001]/g, '').replace(/manoldonev\/second-shift(?![\w-])/gi, (m) => hold(m));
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
const COMMAND = /^\s*<command-(?:message|name|args)>/;
function commandOf(t) {
  if (!COMMAND.test(t)) return null;
  const name = /<command-name>\s*\/?([^<]*?)\s*<\/command-name>/.exec(t)?.[1]; if (!name) return null;
  const args = /<command-args>([\s\S]*?)<\/command-args>/.exec(t)?.[1].trim() ?? '';
  return { name, args, text: `/${name}${args ? ' ' + args : ''}` };
}

const SUBCOMMANDS = /^(?:aws|brew|bun|cargo|claude|docker|dotnet|gcloud|gh|git|go|gradle|gradlew|helm|kubectl|make|mvn|mvnw|npm|npx|pip3?|pnpm|poetry|systemctl|terraform|uv|yarn)$/;
const TAKES_VALUE = /^(?:-C|-c|-R|-f|-n|--repo|--cwd|--prefix|--git-dir|--work-tree|--context|--namespace)$/;
function shapeOf(tool, input) {
  if (tool !== 'Bash' || typeof input?.command !== 'string') return { shape: tool, compound: false };
  const cmd = input.command.replace(/^(?:\s*#[^\n]*\n)+/, '').trim();
  const words = []; let word = null; let q = ''; let compound = false; let i = 0;
  const push = () => { if (word !== null) words.push(word); word = null; };
  for (; i < cmd.length; i++) {
    const c = cmd[i];
    if (q !== "'" && (c === '`' || (c === '$' && cmd[i + 1] === '('))) compound = true;
    if (q) {
      if (c === q) q = ''; else if (c === '\\' && q === '"') word += cmd[++i] ?? ''; else word += c;
    } else if (c === '"' || c === "'") { q = c; word ??= ''; }
    else if (c === '\\') { i++; if (cmd[i] !== '\n') word = (word ?? '') + (cmd[i] ?? ''); }
    else if (c === '&' && (cmd[i - 1] === '>' || cmd[i + 1] === '>')) word = (word ?? '') + c;
    else if (';|&\n'.includes(c)) { if (/[^\s;&|]/.test(cmd.slice(i))) compound = true; break; }
    else if (/\s/.test(c)) push(); else word = (word ?? '') + c;
  }
  push();
  while (words.length && (/^[A-Za-z_]\w*=/.test(words[0]) || /^[({!]$/.test(words[0]))) words.shift();
  const program = path.basename(words[0] ?? '') || 'unknown';
  let sub = '';
  if (SUBCOMMANDS.test(program)) {
    for (let w = 1; w < words.length; w++) {
      if (TAKES_VALUE.test(words[w])) w++;
      else if (!words[w].startsWith('-')) { if (/^[\w:.@/-]+$/.test(words[w])) sub = ' ' + words[w]; break; }
    }
  }
  return { shape: program + sub, compound };
}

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
    if (t && !isNoise(t)) { s.said.push({ at, kind: 'queued', text: t }); queued.push(t); }
  };

  const readFile = (file, agent) => {
    const calls = new Map(); const uuids = new Set(); const turns = agent ? new Set() : s.turns;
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
      if (!agent) {
        s.name = o.customTitle ?? o.agentName ?? s.name;
        if (typeof o.cwd === 'string') s.cwd ??= o.cwd;
        s.branch ??= branch || null;
        s.claude ??= o.version ?? null;
        if (o.type === 'queue-operation' && o.operation === 'enqueue') enqueue(at, o.content);
        const a = o.attachment;
        if (a?.type === 'queued_command' && a.commandMode !== 'task-notification' && (a.origin?.kind ?? 'human') === 'human') {
          const t = typeof a.prompt === 'string' ? a.prompt : textOf(a.prompt); if (!isNoise(t)) say(at, 'queued', t);
        }
      }
      const content = o.message?.content;
      if (o.type === 'assistant') {
        afterNo = false;
        if (o.message?.model !== '<synthetic>') turns.add(o.message?.id ?? o.uuid ?? n);
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type === 'tool_use') {
            calls.set(b.id, b); s.tools[b.name] = (s.tools[b.name] ?? 0) + 1;
            if (b.name === 'Skill') {
              addSkill(b.input?.skill, 'Skill call');
              for (const k of keysGiven(b.input?.skill, b.input?.args ?? '')) s.keys.add(k);
            }
          }
        }
        const t = textOf(content).trim(); if (t && !agent && !o.isSidechain) s.final = t;
      } else if (o.type === 'user') {
        for (const b of Array.isArray(content) ? content : []) {
          if (b?.type !== 'tool_result') continue;
          const call = calls.get(b.tool_use_id); const tool = call?.name ?? 'unknown';
          const text = typeof b.content === 'string' ? b.content : (b.content ?? []).map((x) => x?.text ?? '').join('\n');
          const no = refusalOf(o);
          if (no?.byOperator) { s.interrupts.push({ at, text }); afterNo = true; }
          else if (no) s.denials.push({ at, tool, ...shapeOf(tool, call?.input), reason: no.reason, text });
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
        s.first ??= { at, text: command?.text ?? t };
        say(at, command ? 'command' : 'typed', command?.text ?? t);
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
  s.records = s.blind ? recordFiles(s.first?.text ?? '') : 0;
  return s;
}

// The words "decision record" are in every blind prompt, so only a file header of the diff counts.
function recordFiles(prompt) {
  const all = prompt.split('\n'); const from = all.indexOf('<diff>');
  let to = from < 0 ? -1 : all.indexOf('</diff>', from); if (to < 0) to = all.length;
  return all.slice(from + 1, to).filter((l) => /^diff --git .*-(?:decisions|plan)\.md"?(?:\s|$)/.test(l)).length;
}

// ---- digest and report ---------------------------------------------------------------------------------------

const KEEP = { first: 1000, final: 2000, said: 2000, other: 500 };
const clip = (s, n) => (s.length > n ? `${s.slice(0, n)} … [cut]` : s);
// Text is masked before it is cut to size: a cut secret or name would no longer match its rule.
const headOf = (s, n) => (s.length > n * 20 ? s.slice(0, n * 20).replace(/\S*$/, '') : s);

function digestOf(s, standIns) {
  const or = (v) => (v === null || v === undefined || v === '' ? 'unknown' : v);
  const versions = Object.fromEntries(PLUGINS.filter((p) => s.based[p] ?? s.seen[p]).map((p) => [p, [...(s.based[p] ?? s.seen[p])]]));
  const list = (items, n) => items.map((x) => ({ ...x, text: headOf(x.text, n) }));
  const raw = {
    name: or(s.name), branch: or(s.branch), tools: s.tools, said: list(s.said, KEEP.said), interrupts: list(s.interrupts, KEEP.other),
    toolErrors: list(s.errors, KEEP.other), denials: list(s.denials, KEEP.other),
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
    findings: s.records ? [{ detector: 'decision record in a blind prompt', at: s.first.at, files: s.records }] : [],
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
function readFirst(digests) {
  const order = (d) => [hits(d), d.toolErrors.length, d.interrupts.length];
  return [...digests].sort((a, b) => {
    const x = order(a); const y = order(b);
    return y[0] - x[0] || y[1] - x[1] || y[2] - x[2] || (a.to < b.to ? 1 : a.to > b.to ? -1 : 0) || (a.session < b.session ? -1 : 1);
  }).slice(0, 10);
}

function reportOf(digests, c, first) {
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
    `- Sessions with no known plugin version: ${digests.filter((d) => d.pluginVersions === 'unknown').length}.`, '',
    'Not covered: other Claude directories on this machine, and deleted transcripts. A name or a ticket key that is only in free text is not masked.',
    'A secret that no name announces and that has no known shape is not masked. A name inside a longer word, such as a repo name with a number attached, is not masked either.', '');
  if (!digests.length) return out.join('\n');

  out.push('A pointer is a session id, the agent id for a subagent, and a line. The digest of a session is `digests/<session id>.json`, beside this report.', '',
    '## Read first', '', table(['Session', 'Class', 'Started', 'Detector hits', 'Tool errors', 'Interrupts'],
      first.map((d) => [d.session, d.class, `${d.started.how}: ${d.started.what}`, hits(d), d.toolErrors.length, d.interrupts.length])), '');

  const leaks = digests.flatMap((d) => d.findings.map((f) => [f.at, d.class, d.started.what, f.files]));
  out.push('## Decision record in a blind prompt', '', leaks.length
    ? table(['Pointer', 'Class', 'Review', 'Record or plan files in the diff'], leaks)
    : `None, in ${digests.filter((d) => ['plain', 'pass1'].includes(d.started.what)).length} blind sessions.`, '');

  const groups = new Map();
  for (const d of digests) for (const x of d.denials) {
    const k = JSON.stringify([x.reason, x.shape + (x.compound ? ' (compound)' : '')]);
    groups.set(k, [...(groups.get(k) ?? []), { at: x.at, class: d.class }]);
  }
  out.push('## Permission denials', '', groups.size
    ? table(['Reason', 'Command shape', 'Real', 'Benchmark', 'Pointers'], [...groups].sort((a, b) => b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1))
      .map(([k, v]) => [...JSON.parse(k), ...split(v), v.slice(0, 3).map((x) => x.at).join('; ') + (v.length > 3 ? `; and ${v.length - 3} more` : '')]))
    : 'None.', '');

  const started = new Map();
  for (const d of digests) { const k = `${d.started.how}: ${d.started.what}`; started.set(k, [...(started.get(k) ?? []), d]); }
  out.push('## Sessions by start', '', table(['Started', 'Real', 'Benchmark', 'Tool errors', 'Interrupts'], [...started].sort((a, b) => b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1))
    .map(([k, v]) => [k, ...split(v), v.reduce((n, d) => n + d.toolErrors.length, 0), v.reduce((n, d) => n + d.interrupts.length, 0)])), '');
  return out.join('\n');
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
  if (args.length > 1 || (args.length && !/^[1-9]\d{0,4}$/.test(args[0]))) fail(2, 'usage: sweep [days], where days is a whole number from 1 to 99999 (default 7)');
  const days = Number(args[0] ?? 7);
  const claude = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude');
  const projects = path.join(claude, 'projects');
  let folders;
  try { folders = fs.readdirSync(projects).sort(); } catch (e) { fail(3, `no transcript directory that can be read at ${projects} (${e.code})`); }

  const now = new Date(); const since = now.getTime() - days * DAY;
  const c = { now, days, scanned: 0, sessions: 0, older: 0, sweepOnly: 0, broken: 0, brokenIn: 0, unreadable: [] };
  const out = path.join(claude, 'second-shift', 'sweeps');
  const standIns = new StandIns(path.join(out, 'key.json'));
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
  const report = reportOf(digests, c, first);
  const dir = path.join(out, now.toISOString().replace(/[:.]/g, '-'));
  fs.mkdirSync(path.join(dir, 'digests'), { recursive: true, mode: 0o700 });
  standIns.save();
  const used = new Map();
  // Two project folders can hold a transcript with one session id.
  const fileOf = new Map(digests.map((d) => {
    const n = (used.get(d.session) ?? 0) + 1; used.set(d.session, n);
    return [d, path.join(dir, 'digests', `${d.session}${n > 1 ? `-${n}` : ''}.json`)];
  }));
  for (const [d, file] of fileOf) fs.writeFileSync(file, JSON.stringify(d, null, 2) + '\n', { mode: 0o600 });
  fs.writeFileSync(path.join(dir, 'report.md'), report, { mode: 0o600 });

  console.log(`Report: ${path.join(dir, 'report.md')}`);
  console.log(digests.length ? `Sessions matched: ${digests.length}. Digests to read first:` : 'No session in this period ran a second-shift skill.');
  for (const d of first) console.log(fileOf.get(d));
}

try { main(); } catch (e) { fail(1, e.message); }
