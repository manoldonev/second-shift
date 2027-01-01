#!/usr/bin/env node
// runtime-shim-selftest.mjs — execute WHOLE production Workflow `.mjs` bodies the way
// the Workflow runtime does, and assert their real dispatch ladders behaviorally.
//
// Does not prove anything about the Workflow runtime itself (concurrency caps, real
// model dispatch, journal semantics). Those are out of reach of a model-free CI.
//
// The shim lives in `runtime-shim-lib.mjs`. Its meta-strip is a balanced-brace scan, not a
// parser. That is sound because Case R below lints every sibling workflow for meta-literal
// purity, so a brace inside a string in the meta block cannot ship.
//
// Exit code = number of failed checks (repo selftest convention).

import { execFileSync, spawnSync } from 'node:child_process'
import { chmodSync, existsSync, linkSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import {
  makeBudget,
  makeFakeAgent,
  makeRunner,
  noop,
  parallel,
  pipeline,
  reviewBlock,
  stripMeta,
} from './runtime-shim-lib.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const CODE_REVIEW_MJS = join(HERE, 'code-review.mjs')

let PASS = 0
let FAIL = 0
const pass = (m) => {
  PASS++
  console.log(`  ok   ${m}`)
}
const fail = (m) => {
  FAIL++
  console.error(`  FAIL ${m}`)
}
const eq = (m, actual, expected) => {
  const a = JSON.stringify(actual)
  const e = JSON.stringify(expected)
  a === e ? pass(m) : fail(`${m}\n         expected ${e}\n         actual   ${a}`)
}
const ok = (m, cond, detail) => (cond ? pass(m) : fail(detail === undefined || detail === '' ? m : `${m}\n         ${detail}`))

// A well-formed REVIEW_RESULT block for code-review's FINDINGS_SCHEMA. The field names
// and the verdict enum are exact — production's validateShape rejects a near-miss, which is
// the point.
const findingsBlock = (verdict = 'approve') =>
  reviewBlock({
    verdict,
    findings: [{ severity: 'minor', title: 't', description: 'd', confidence: 70, file: 'f.ts', line: 1 }],
  })

const runCodeReview = (behaviors, argsOverride = {}) => {
  const f = makeFakeAgent(behaviors)
  const logs = []
  const args = {
    worktree: '/tmp/wt',
    base: 'aaa',
    head: 'bbb',
    issue: '214',
    reviewers: ['review-toolkit:complexity-reviewer'],
    changedFiles: ['a.ts'],
    config: { reviewers: {} },
    ...argsOverride,
  }
  return makeRunner(CODE_REVIEW_MJS)(f.agent, parallel, pipeline, args, (m) => logs.push(String(m)), noop, undefined).then((r) => ({
    result: r,
    calls: f.calls,
    logs,
  }))
}

console.log('[runtime-shim-selftest]')

// ---------------------------------------------------------------------------
// Case A — the shim mechanically works on both production bodies.
// ---------------------------------------------------------------------------
console.log('── Case A: meta-strip + wrap executes production bodies')
for (const [name, path] of [
  ['code-review.mjs', CODE_REVIEW_MJS],
  ['intake-fanout.mjs', join(HERE, 'intake-fanout.mjs')],
]) {
  try {
    makeRunner(path)
    pass(`A ${name} strips its meta block and compiles under the runtime wrapper`)
  } catch (e) {
    fail(`A ${name} failed to compile under the runtime wrapper: ${e.message}`)
  }
}
// The wrapper is load-bearing precisely because the naive forms fail. Pin that the body
// really does carry a top-level return (the reason `node --check` cannot be used here).
{
  const raw = readFileSync(CODE_REVIEW_MJS, 'utf8')
  ok('A code-review.mjs carries a top-level return (why node --check cannot check it)', /\n\s{0,2}return \{/.test(raw))
}

// ---------------------------------------------------------------------------
// Case B — code-review.mjs reviewer dispatch ladder (the real one).
// ---------------------------------------------------------------------------
console.log('── Case B: code-review.mjs text-contract ladder')

// The opening words of the retry nudge an empty reply earns.
const ESCALATED_MARK = 'YOUR PREVIOUS ATTEMPT AT THIS EXACT REVIEW DIED HAVING WRITTEN NOTHING'

{
  const { result, calls } = await runCodeReview([findingsBlock('approve')])
  eq('B1 success first try returns the parsed result', result.reviewers[0].result.verdict, 'approve')
  eq('B1 success first try dispatches exactly once', calls.length, 1)
  ok('B1 a first-try success carries no retried/failed flags', !result.reviewers[0].retried && !result.reviewers[0].failed)
  eq('B1 range is the THREE-DOT form', result.range, 'aaa...bbb')
  ok('B1 the reviewer is told to diff the three-dot range', calls[0].prompt.includes("`git -C '/tmp/wt' diff 'aaa...bbb'`"), calls[0].prompt)
  ok('B1 attempt 0 carries no escalated emit text', !calls[0].prompt.includes(ESCALATED_MARK))
  eq('B1 the return is exactly range, worktree, reviewers', Object.keys(result).sort(), ['range', 'reviewers', 'worktree'])
}

for (const reviewer of ['complexity-reviewer', 'unit-test-mutation-reviewer', 'scope-completeness-reviewer']) {
  const run = async (head) =>
    (await runCodeReview([findingsBlock('approve')], { reviewers: [`review-toolkit:${reviewer}`], head })).calls[0].prompt
  const hostile = await run('x$(id)')
  ok(`B1 ${reviewer} gets a branch name with a $(…) only between single quotes`, hostile.includes("diff 'aaa...x$(id)'`"), hostile)
  const quoted = await run("x'$(id)'")
  ok(`B1 ${reviewer} gets no command for a branch name with a single quote`, !/git -C/.test(quoted) && /Read, Grep and Glob/.test(quoted), quoted)
}

{
  const sha = '0123456789abcdef0123456789abcdef01234567'
  const FROM_COMMIT = `show '${sha}:<path>'`
  const NO_COMMIT = 'No commit of the repo\'s base branch could be read'
  for (const reviewer of ['complexity-reviewer', 'unit-test-mutation-reviewer', 'scope-completeness-reviewer']) {
    const run = async (extra) => (await runCodeReview(['', findingsBlock('approve')], { reviewers: [`review-toolkit:${reviewer}`], ...extra })).calls.map((c) => c.prompt)
    const at = await run({ contextBase: sha })
    ok(`B1 ${reviewer} is told to read the repo's context at the commit, on the retry too`, at.length === 2 && at.every((p) => p.includes(FROM_COMMIT) && !p.includes(NO_COMMIT)), at[0])
    const none = await run({ contextBase: 'none' })
    ok(`B1 ${reviewer} is told that no commit could be read`, none.length === 2 && none.every((p) => p.includes(NO_COMMIT) && !p.includes(':<path>')), none[0])
    const without = await run({})
    ok(`B1 ${reviewer} is told neither without contextBase`, without.length === 2 && without.every((p) => !p.includes(':<path>') && !p.includes(NO_COMMIT)), without[0])
  }
  const repo = mkdtempSync(join(tmpdir(), 'runtime-shim-tracked.'))
  try {
    const git = (input, ...argv) => execFileSync('git', ['-C', repo, ...argv], { input, encoding: 'utf8' }).trim()
    git('', 'init', '-q')
    const blob = git('x', 'hash-object', '-w', '--stdin')
    const folder = join(repo, '.claude/second-shift')
    mkdirSync(folder, { recursive: true })
    mkdirSync(join(repo, 'tools/agent'), { recursive: true })
    symlinkSync('tools/agent', join(repo, 'linked'))
    for (const name of ['security-rules.md', 'complexity-exemptions.md', 'performance-thresholds.md', 'own.md']) writeFileSync(join(folder, name), 'x')
    writeFileSync(join(repo, 'tools/agent/rules.md'), 'x')
    // What the index calls each file. macOS opens the file by that name too; a hard link stands in on a disk that does not.
    const inIndex = {
      '.Claude/Second-Shift/Security-Rules.md': '.claude/second-shift/security-rules.md',
      '.claude/second-shift/complexity-exemption\u017f.md': '.claude/second-shift/complexity-exemptions.md',
      '.claude/\u017fecond-shift/performance-thresholds.md': '.claude/second-shift/performance-thresholds.md',
      'tools/agent/rules.md': 'tools/agent/rules.md',
    }
    for (const [path, file] of Object.entries(inIndex)) {
      git('', 'update-index', '--add', '--cacheinfo', `100644,${blob},${path}`)
      if (existsSync(join(repo, path))) continue
      mkdirSync(dirname(join(repo, path)), { recursive: true })
      linkSync(join(repo, file), join(repo, path))
    }
    for (const contextBase of [sha, 'none']) {
      const { calls } = await runCodeReview([findingsBlock('approve')], { contextBase })
      const command = (calls[0].prompt.match(/`([^`]*'<its folder>'[^`]*)`/) || [])[1] || 'echo no command'
      const tracks = (dir, name) => spawnSync('bash', ['-c', command.replaceAll('<its folder>', dir).replaceAll('<its name>', name)], { encoding: 'utf8' }).stdout.trim()
      const at = contextBase === sha ? 'a commit' : contextBase
      eq(`B1 with ${at}, the given check finds a tracked file whose folder and name have another letter case`, tracks(folder, 'security-rules.md'), 'tracked')
      eq(`B1 with ${at}, the given check finds a file that git tracks under a name with a letter that only the disk folds`, tracks(folder, 'complexity-exemptions.md'), 'tracked')
      eq(`B1 with ${at}, the given check finds a file that git tracks in a folder with such a letter`, tracks(folder, 'performance-thresholds.md'), 'tracked')
      eq(`B1 with ${at}, the given check finds a tracked file through a linked folder`, tracks(join(repo, 'linked'), 'rules.md'), 'tracked')
      eq(`B1 with ${at}, the given check does not find the operator's own file`, tracks(folder, 'own.md'), '')
    }
  } finally {
    rmSync(repo, { recursive: true, force: true })
  }
  for (const contextBase of ['', 'origin/main']) {
    let threw = ''
    try {
      await runCodeReview([findingsBlock('approve')], { contextBase })
    } catch (e) {
      threw = String(e)
    }
    ok(`B1 a contextBase of '${contextBase}' throws before any dispatch`, /contextBase/.test(threw), threw)
  }
}

{
  let threw = ''
  try {
    await runCodeReview([findingsBlock('approve')], { reviewers: [] })
  } catch (e) {
    threw = String(e)
  }
  ok('B1 an empty reviewers[] throws before any dispatch', /non-empty array/.test(threw))
}

{
  // Contract miss (no sentinel) then success: the retry repeats the prompt unchanged. An agent
  // that wrote prose needs the format, not an order to stop exploring.
  const { result, calls } = await runCodeReview(['I have thoughts but no sentinel.', findingsBlock('approve')])
  eq('B2 retry after a text-contract miss recovers', result.reviewers[0].result.verdict, 'approve')
  eq('B2 retry dispatches exactly twice', calls.length, 2)
  ok('B2 the second dispatch is labelled a retry', String(calls[1].opts.label).includes('retry'))
  eq('B2 the retry after a sentinel-less reply repeats the prompt unchanged', calls[1].prompt, calls[0].prompt)
  ok('B2 and carries no escalated emit text', !calls[1].prompt.includes(ESCALATED_MARK) && !String(calls[1].opts.label).includes('escalated'))
  ok('B2 a recovered retry is indistinguishable from a first-try success', !result.reviewers[0].failed)
}

{
  // Sentinel present but unparseable on both attempts -> the structured-emitter fallback.
  const bad = 'REVIEW_RESULT\n```json\n{not valid json,,,}\n```'
  // The emitter leg carries the schema, so the runtime hands back a validated OBJECT.
  const emitterObject = {
    verdict: 'request-changes',
    findings: [{ severity: 'major', title: 't', description: 'd', confidence: 80 }],
  }
  const { result, calls } = await runCodeReview([bad, bad, emitterObject])
  eq('B3 emitter fallback recovers a sentinel-bearing unparseable block', result.reviewers[0].result.verdict, 'request-changes')
  eq('B3 emitter fallback costs a third dispatch', calls.length, 3)
  eq('B3 the fallback is the tool-less structured-emitter', calls[2].opts.agentType, 'review-toolkit:structured-emitter')
  ok('B3 the emitter is the ONLY schema carrier in the ladder', !!calls[2].opts.schema && !calls[0].opts.schema && !calls[1].opts.schema)
}

{
  // Empty text on both attempts = the maxTurns-cap death. Must be dark AND must carry
  // the turn-budget error signature, which is what points triage at an emit deadline
  // rather than at the parser.
  const { result, calls } = await runCodeReview(['', ''])
  const r = result.reviewers[0]
  eq('B4 turn-cap death dispatches twice then gives up', calls.length, 2)
  eq('B4 turn-cap death yields a null result', r.result, null)
  ok('B4 turn-cap death carries the twice-dead markers', r.retried === true && r.failed === true)
  ok('B4 turn-cap death is reported as turn-budget, not a parser miss', String(r.error).startsWith('turn-budget:'))
  ok('B4 attempt 0 carries no escalated emit text', !calls[0].prompt.includes(ESCALATED_MARK))
  ok('B4 the retry after an empty reply carries the escalated emit text', calls[1].prompt.includes(ESCALATED_MARK), calls[1].prompt)
  ok('B4 the escalated text sits ahead of the result format', calls[1].prompt.indexOf(ESCALATED_MARK) < calls[1].prompt.lastIndexOf('REVIEW_RESULT'))
  eq('B4 the escalated retry is labelled as one', calls[1].opts.label, 'review-toolkit:complexity-reviewer (retry, escalated)')
}

{
  const { result, calls } = await runCodeReview(['', findingsBlock('approve')])
  eq('B4b an escalated retry that emits recovers the review', result.reviewers[0].result.verdict, 'approve')
  ok('B4b and it was the escalated prompt that recovered it', calls[1].prompt.includes(ESCALATED_MARK))
}

{
  // Text produced, but never a sentinel -> dark with the OTHER error string: the two causes
  // must stay distinguishable.
  const { result } = await runCodeReview(['prose only', 'prose only again'])
  ok('B5 sentinel-less text is dark via the text-contract string', String(result.reviewers[0].error).startsWith('text-contract:'))
  ok('B5 sentinel-less text still carries the twice-dead markers', result.reviewers[0].retried === true)
}

{
  // A hard dispatch throw on the FIRST attempt returns immediately — production does
  // NOT retry a transport/permission/budget throw, only a text-contract miss.
  const { result, calls } = await runCodeReview([{ throw: 'boom' }])
  eq('B6 a first-attempt throw is NOT retried', calls.length, 1)
  eq('B6 a thrown dispatch yields a null result', result.reviewers[0].result, null)
  ok('B6 the throw is forwarded, never dropped', String(result.reviewers[0].error).includes('boom'))
  ok('B6 a first-attempt throw is NOT flagged twice-dead', !result.reviewers[0].retried && !result.reviewers[0].failed)
}

{
  // The `retry failed:` branch is reachable only when attempt 0 MISSES the contract
  // (no throw) and attempt 1 then throws — the one path that flags twice-dead on a throw.
  const { result, calls } = await runCodeReview(['no sentinel here', { throw: 'died on retry' }])
  eq('B7 miss-then-throw dispatches twice', calls.length, 2)
  ok('B7 a throw on the retry IS flagged twice-dead', result.reviewers[0].retried === true && result.reviewers[0].failed === true)
  ok('B7 the error names the retry', String(result.reviewers[0].error).includes('retry failed'))
}

// ---------------------------------------------------------------------------
// Case C — code-review.mjs budget clean-skip (all-or-nothing).
// ---------------------------------------------------------------------------
console.log('── Case C: code-review.mjs budget clean-skip')
{
  const f = makeFakeAgent([findingsBlock()])
  const args = {
    worktree: '/tmp/wt',
    base: 'aaa',
    head: 'bbb',
    issue: '214',
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: {} },
  }
  const result = await makeRunner(CODE_REVIEW_MJS)(f.agent, parallel, pipeline, args, noop, noop, makeBudget(100000, 0))
  eq('C1 exhausted budget returns the budgetExhausted marker', result.budgetExhausted, true)
  eq('C1 exhausted budget dispatches NOTHING (all-or-nothing)', f.calls.length, 0)
  eq('C1 exhausted budget yields an empty reviewer set by construction', result.reviewers, [])
}

// ---------------------------------------------------------------------------
// Case H — the config review-lead's dispatch passes reaches the dispatched agents.
//
// review-lead is the script's one caller, and its dispatch block names the config groups it
// passes. Both reads here fail silently when a group is missing — a model override falls
// back to the shipped table, the tracker defaults to github — so the case takes the group
// names from that block, picks exactly those groups out of a whole consumer config, and
// runs the production body on the result. A dispatch that passes no config, or the whole
// config under one name, picks nothing and H1/H2 go red.
//
// H2/H3 are a pair: H3 runs the same dispatch with no tracker group and must word the
// fetch the other way.
// ---------------------------------------------------------------------------
console.log('── Case H: the config review-lead passes reaches the dispatched agents')
const CONSUMER_CONFIG = {
  configVersion: 3,
  tracker: { type: 'jira', writes: false },
  commands: { app: { lint: 'lint', typecheck: null, test: 'test', format: null } },
  reviewers: { remove: ['db-reviewer'], modelOverrides: { 'complexity-reviewer': 'fable' } },
  paths: { plansDir: 'docs/plans' },
}
const dispatchedConfig = (() => {
  const skill = readFileSync(join(HERE, '..', 'skills', 'review-lead', 'SKILL.md'), 'utf8')
  const dispatch = skill.match(/Workflow\(\{ scriptPath: "[^"]*code-review\.mjs",[\s\S]*?\}\)\n/)
  const groups = dispatch && dispatch[0].match(/\bconfig: \{([^}]*)\}/)
  const names = groups ? groups[1].split(',').map((s) => s.trim()).filter(Boolean) : []
  return Object.fromEntries(names.filter((n) => n in CONSUMER_CONFIG).map((n) => [n, CONSUMER_CONFIG[n]]))
})()
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: dispatchedConfig,
  })
  eq('H1 a configured model override reaches the dispatched agent', calls[0]?.opts?.model, 'fable')
}
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:scope-completeness-reviewer'],
    issue: 'PROJ-12',
    config: dispatchedConfig,
  })
  const p = String(calls[0]?.prompt ?? '')
  ok('H2a the scope-completeness prompt was dispatched', /Verify scope completeness/.test(p), p)
  ok('H2b under jira the prompt names a JIRA ticket, not a GitHub issue', p.includes('JIRA ticket PROJ-12') && !/GitHub issue/.test(p), p)
  ok('H2c under jira the fetch goes to the Atlassian MCP, not gh', /Atlassian MCP for key `PROJ-12`/.test(p) && !/gh issue view/.test(p), p)
  const query = (p.match(/ToolSearch with query "([^"]*)"/) || [])[1] ?? ''
  eq('H2d under jira the ToolSearch query is the bare tool names of both Atlassian MCP versions', query.split(' ').sort(), ['discover', 'executeRead', 'getAccessibleAtlassianResources', 'getJiraIssue', 'getJiraIssueRemoteIssueLinks', 'listJiraIssueRemoteIssueLinks'])
  ok('H2e under jira the prompt names no MCP server', p !== '' && !p.includes('mcp__'), p)
}
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:scope-completeness-reviewer'],
    issue: '77',
    config: { reviewers: {} },
  })
  const p = String(calls[0]?.prompt ?? '')
  ok('H3a the scope-completeness prompt was actually dispatched (anti-vacuity)', /Verify scope completeness/.test(p))
  ok('H3b no tracker group words it as a GitHub issue fetched with gh', /GitHub issue #77/.test(p) && /gh issue view 77/.test(p) && !/Atlassian MCP/.test(p), p)
  ok('H3c no spec arg names no decision record', !/Decision record/.test(p))
}
{
  // H6 — the command that stands in review-lead and says whether a PR changed what defines the repo's own reviewers.
  const skill = readFileSync(join(HERE, '..', 'skills', 'review-lead', 'SKILL.md'), 'utf8')
  const command = (skill.match(/```bash\n(\(cd [^`]*cannot be read'\n)```/) || [])[1] || 'echo no command'
  const top = mkdtempSync(join(tmpdir(), 'runtime-shim-defs.'))
  const AGENT = '.claude/agents/orders.md'
  const put = (repo, path, text) => {
    mkdirSync(dirname(join(repo, path)), { recursive: true })
    writeFileSync(join(repo, path), text)
  }
  const link = (repo, target, path) => {
    mkdirSync(dirname(join(repo, path)), { recursive: true })
    symlinkSync(target, join(repo, path))
  }
  let n = 0
  const changed = (base, pr, from, checkout = () => {}) => {
    const repo = join(top, `r${++n}`)
    const git = (...argv) => execFileSync('git', ['-C', repo, '-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false', ...argv], { encoding: 'utf8' }).trim()
    const commit = (change) => {
      change(repo)
      git('add', '-Af')
      git('commit', '-q', '-m', 'c')
      return git('rev-parse', 'HEAD')
    }
    mkdirSync(repo)
    git('init', '-q')
    const sha = commit((r) => {
      put(r, 'src/a.ts', 'a')
      base(r)
    })
    commit(pr)
    checkout(repo)
    const text = command.replaceAll('<context sha>', from ?? sha).replaceAll('<scratch dir>', top)
    return spawnSync('bash', ['-c', text], { cwd: join(repo, 'src'), encoding: 'utf8' }).stdout.trim()
  }
  try {
    const plain = (r) => put(r, AGENT, 'x')
    eq('H6 a changed definition prints its line', changed(plain, (r) => put(r, AGENT, 'y')), AGENT)
    eq('H6 an added definition in a subfolder prints its line', changed(plain, (r) => put(r, '.claude/agents/more/new one.md', 'y')), '.claude/agents/more/new one.md')
    eq('H6 a changed file behind a linked agents folder prints a line', changed(
      (r) => { put(r, 'tools/agents/orders.md', 'x'); link(r, '../tools/agents', '.claude/agents') },
      (r) => put(r, 'tools/agents/orders.md', 'y')), AGENT)
    eq('H6 a changed file behind a linked definition prints a line', changed(
      (r) => { put(r, 'docs/orders.md', 'x'); link(r, '../../docs/orders.md', AGENT) },
      (r) => put(r, 'docs/orders.md', 'y')), AGENT)
    eq('H6 a changed file behind a linked .claude prints a line', changed(
      (r) => { put(r, 'tools/agent/agents/orders.md', 'x'); link(r, 'tools/agent', '.claude') },
      (r) => put(r, 'tools/agent/agents/orders.md', 'y')), AGENT)
    eq('H6 an agents folder that the PR replaces with a link prints a line', changed(
      (r) => { put(r, 'tools/agents/orders.md', 'x'); put(r, '.claude/notes.md', 'x') },
      (r) => link(r, '../tools/agents', '.claude/agents')), '.claude/agents')
    eq('H6 a .claude that the PR adds as a link prints a line', changed(
      (r) => put(r, 'tools/agent/agents/orders.md', 'x'),
      (r) => link(r, 'tools/agent', '.claude')), '.claude')
    eq('H6 other files, settings included, print nothing', changed(plain, (r) => {
      put(r, '.claude/settings.json', '{}')
      put(r, 'src/a.ts', 'b')
    }), '')
    eq('H6 a repo with no agents folder prints nothing', changed(() => {}, (r) => put(r, 'src/a.ts', 'b')), '')
    for (const from of ['none', '0123456789abcdef0123456789abcdef01234567']) {
      eq(`H6 with the commit ${from}, it says that the changes cannot be read`, changed(plain, (r) => put(r, 'src/a.ts', 'b'), from), 'cannot be read')
    }
    // the search for docs/a.md fails on the locked folder, and src/gone.ts, which the PR deletes, needs no search
    let locked
    try {
      eq('H6 a folder that cannot be read is said, also when a later file needs no search', changed(
        (r) => { plain(r); put(r, 'docs/a.md', 'x'); put(r, 'src/gone.ts', 'x') },
        (r) => { put(r, 'docs/a.md', 'y'); rmSync(join(r, 'src/gone.ts')) },
        undefined,
        (r) => { locked = join(r, '.claude/agents/locked'); mkdirSync(locked); chmodSync(locked, 0) }), 'cannot be read')
    } finally {
      if (locked) chmodSync(locked, 0o700)
    }
  } finally {
    rmSync(top, { recursive: true, force: true })
  }
}
{
  // H4 — a decision record path reaches the scope reviewer as evidence, the path and nothing else.
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:scope-completeness-reviewer'],
    issue: '77',
    spec: 'docs/plans/x-77-decisions.md',
    config: { reviewers: {} },
  })
  ok('H4 the spec path is forwarded to the scope reviewer', /Decision record: the committed decision record `docs\/plans\/x-77-decisions\.md`/.test(String(calls[0]?.prompt ?? '')))
}
{
  // H5 — the PR body's link verb decides the gate: a closing keyword scores the whole ticket, any other verb runs
  // partial mode, no verb says nothing (the reviewer's whole-ticket default), and anything but a bare verb throws.
  const scopePrompt = async (issueLink) => {
    const { calls } = await runCodeReview([findingsBlock()], {
      reviewers: ['review-toolkit:scope-completeness-reviewer'],
      issue: '77',
      ...(issueLink === undefined ? {} : { issueLink }),
    })
    return String(calls[0]?.prompt ?? '')
  }
  const closes = await scopePrompt('Closes')
  const fixed = await scopePrompt('fixed')
  const relates = await scopePrompt('Relates to')
  const none = await scopePrompt(undefined)
  ok('H5a a closing keyword scores the whole ticket', /links the ticket with `Closes`, a closing keyword — score the whole ticket/.test(closes) && !/partial mode/.test(closes))
  ok('H5b closing keywords match in any case and tense', /a closing keyword/.test(fixed) && !/partial mode/.test(fixed))
  ok('H5c a non-closing verb runs partial mode', /links the ticket with `Relates to`, not a closing keyword — partial mode/.test(relates))
  ok('H5d no issueLink adds no ticket-link line', /Verify scope completeness/.test(none) && !/Ticket link/.test(none))
  let threw = ''
  try {
    await scopePrompt('Relates to — only the API half is in scope')
  } catch (e) {
    threw = String(e)
  }
  ok('H5e an issueLink that is more than a bare verb throws', /issueLink must be a bare link verb/.test(threw), threw)
}

// ---------------------------------------------------------------------------
// Case T — the tier seam: a dispatch table names an abstract tier, and a config-resolved map
// turns it into a vendor token (override > table, then map).
//
// T1 alone stays green if the tierMap read is dropped, since the shipped default is the same
// token. T2 retargets the tier, and only a live map read survives it.
// ---------------------------------------------------------------------------
console.log('── Case T: tier resolution through reviewers.tierMap')
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: {} },
  })
  eq('T1 default tierMap resolves code -> sonnet (unchanged for existing consumers)', calls[0]?.opts?.model, 'sonnet')
}
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: { tierMap: { code: 'haiku' } } },
  })
  eq('T2 a custom tierMap value reaches the dispatched model', calls[0]?.opts?.model, 'haiku')
}
{
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: { tierMap: { code: 'haiku' }, modelOverrides: { 'complexity-reviewer': 'opus' } } },
  })
  eq('T3 modelOverrides beats the tierMap', calls[0]?.opts?.model, 'opus')
}
{
  // T4 — MERGE, not replace: retargeting `code` leaves `reasoning` at its shipped default.
  // A replace-semantics implementation resolves this to undefined or to the fallback.
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:security-reviewer'],
    config: { reviewers: { tierMap: { code: 'haiku' } } },
  })
  eq('T4 a partial tierMap leaves untargeted tiers at the shipped default', calls[0]?.opts?.model, 'opus')
}
{
  // T5 — an override may itself NAME a tier (the closed union config-lint enforces),
  // and it resolves through the effective map rather than reaching dispatch raw.
  const { calls } = await runCodeReview([findingsBlock()], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: { modelOverrides: { 'complexity-reviewer': 'reasoning' } } },
  })
  eq('T5 an override naming a tier resolves through the map', calls[0]?.opts?.model, 'opus')
}
{
  const bad = 'REVIEW_RESULT\n```json\n{not valid json,,,}\n```'
  const emitterObject = { verdict: 'approve', findings: [] }
  const { calls } = await runCodeReview([bad, bad, emitterObject], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: {} },
  })
  eq('T6 the emit leg still defaults to haiku', calls[2]?.opts?.model, 'haiku')
}
{
  const bad = 'REVIEW_RESULT\n```json\n{not valid json,,,}\n```'
  const emitterObject = { verdict: 'approve', findings: [] }
  const { calls } = await runCodeReview([bad, bad, emitterObject], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: { modelOverrides: { 'structured-emitter': 'opus' } } },
  })
  eq('T7 the emit leg honors a modelOverrides entry', calls[2]?.opts?.model, 'opus')
}
{
  // A vendor without a haiku-class model can move the sink without naming the agent.
  const bad = 'REVIEW_RESULT\n```json\n{not valid json,,,}\n```'
  const emitterObject = { verdict: 'approve', findings: [] }
  const { calls } = await runCodeReview([bad, bad, emitterObject], {
    reviewers: ['review-toolkit:complexity-reviewer'],
    config: { reviewers: { tierMap: { emit: 'sonnet' } } },
  })
  eq('T8 the emit leg follows a retargeted emit tier', calls[2]?.opts?.model, 'sonnet')
}

// ---------------------------------------------------------------------------
// Case Q — code-review.mjs bare-name normalization. agent() rejects a bare plugin name, and
// those deaths read as a dark panel, so a stale caller must degrade to WORKING.
//
// The RETURNED agentType is the caller's own spelling, because review-lead Step 4b compares the
// returned set against the set it passed as args.reviewers.
// ---------------------------------------------------------------------------
console.log('── Case Q: code-review.mjs bare-name normalization')
{
  const { result, calls, logs } = await runCodeReview([findingsBlock('approve')], {
    reviewers: ['security-reviewer'],
  })
  eq('Q1 a bare plugin name is DISPATCHED qualified', calls[0].opts.agentType, 'review-toolkit:security-reviewer')
  eq('Q1 the qualified key also restores the declared model tier', calls[0].opts.model, 'opus')
  eq('Q1 the RETURNED agentType is the caller-passed spelling (Step 4b compares against it)', result.reviewers[0].agentType, 'security-reviewer')
  ok('Q1 the substitution announces itself', logs.some((l) => /normalized/.test(l) && /review-toolkit:security-reviewer/.test(l)))
  ok('Q1 the review still lands (the whole point: degrade to working)', result.reviewers[0].result.verdict === 'approve')
}
{
  // An already-qualified name is untouched and silent — normalization must not narrate
  // on the path every healthy caller takes.
  const { result, calls, logs } = await runCodeReview([findingsBlock('approve')], {
    reviewers: ['review-toolkit:performance-reviewer'],
  })
  eq('Q2 an already-qualified name dispatches unchanged', calls[0].opts.agentType, 'review-toolkit:performance-reviewer')
  eq('Q2 and returns unchanged', result.reviewers[0].agentType, 'review-toolkit:performance-reviewer')
  ok('Q2 no substitution is logged when none happened', !logs.some((l) => /normalized/.test(l)))
}
{
  // A repo-local `reviewers.add` name matches no table key, so it stays bare end to end
  // and takes the 'sonnet' default. A guessed prefix here would break every consumer's domain
  // reviewer.
  const { result, calls, logs } = await runCodeReview([findingsBlock('approve')], {
    reviewers: ['orders-reviewer'],
  })
  eq('Q3 a repo-local bare name dispatches bare', calls[0].opts.agentType, 'orders-reviewer')
  eq('Q3 and keeps the sonnet default', calls[0].opts.model, 'sonnet')
  eq('Q3 and returns bare', result.reviewers[0].agentType, 'orders-reviewer')
  ok('Q3 nothing is logged for a name that matched no table key', !logs.some((l) => /normalized/.test(l)))
}
{
  const { result, calls } = await runCodeReview(['', ''], { reviewers: ['security-reviewer'] })
  eq('Q4 a normalized dispatch that dies twice is dispatched qualified', calls[0].opts.agentType, 'review-toolkit:security-reviewer')
  eq('Q4 but its dark marker still names the caller-passed spelling', result.reviewers[0].agentType, 'security-reviewer')
  ok('Q4 and is still a well-formed twice-dead marker', result.reviewers[0].result === null && result.reviewers[0].failed === true)
}

// ---------------------------------------------------------------------------
// Case R — Workflow meta literal-purity across every sibling workflows/*.mjs. The Workflow
// runtime requires `export const meta = {...}` to be a PURE LITERAL — a BinaryExpression
// (string concatenation), template literal, call, spread, or identifier value makes it reject
// the whole script at dispatch ("non-literal node type in meta"), which nothing else in CI sees.
//
// The scanned set is a LIST of workflow directories. A workflow outside it is both
// unlinted AND unsafe to drive through the shim, so the discovery assertion below
// walks the plugin root's siblings and fails on any workflows/ dir not in the list.
// Adding a directory means one entry here, and it cannot be silently forgotten.
// ---------------------------------------------------------------------------
console.log('── Case R: workflow meta literal-purity (relocated from design-sync-selftest Case I)')
{
  const { readdirSync, existsSync, statSync } = await import('node:fs')
  const PLUGIN_SIBLINGS = join(HERE, '..', '..')
  const WORKFLOW_DIRS = [HERE].filter((d) => existsSync(d))
  const discovered = readdirSync(PLUGIN_SIBLINGS)
    .map((s) => join(PLUGIN_SIBLINGS, s, 'workflows'))
    .filter((d) => existsSync(d) && statSync(d).isDirectory())
  // Extracted rather than inlined so its FAIL branch can be driven with a synthetic
  // tree: a discovery check that only ever sees the real, currently-clean layout
  // asserts nothing about what it does when a directory IS missing from the list.
  const unlistedDirs = (found, listed) => found.filter((d) => !listed.includes(d))
  const unlisted = unlistedDirs(discovered, WORKFLOW_DIRS)
  ok(
    `R-discovery every workflows/ dir under the plugin root is in the scanned set (${discovered.length})`,
    unlisted.length === 0,
  )
  const planted = join(PLUGIN_SIBLINGS, 'planted-skill', 'workflows')
  eq(
    'R-discovery-nv a workflows/ dir outside the scanned set is reported, not silently skipped',
    unlistedDirs([...discovered, planted], WORKFLOW_DIRS),
    [planted],
  )
  const metaFiles = WORKFLOW_DIRS.flatMap((dir) =>
    readdirSync(dir)
      .filter((f) => f.endsWith('.mjs'))
      .sort()
      .map((f) => [dir === HERE ? f : `${dir}/${f}`, readFileSync(join(dir, f), 'utf8')]),
  )
    // Line-start anchor: `export const meta` may legitimately appear INSIDE a string
    // elsewhere — only a top-level declaration counts.
    .filter(([, src]) => /^export const meta = \{/m.test(src))
  ok('R0 workflow scripts with `export const meta` found (glob not broken)', metaFiles.length > 0)
  for (const [file, src] of metaFiles) {
    // Meta block = from `export const meta = {` at line start to the first `}` at line
    // start (hand-style formatting invariant across these files).
    const m = src.match(/^export const meta = \{([\s\S]*?)\n\}/m)
    if (!m) {
      fail(`R meta-purity: ${file} — could not extract the meta block (formatting drifted?)`)
      continue
    }
    // Strip string literals in ONE left-to-right alternation pass (two sequential passes
    // mis-nest when a double-quoted string contains apostrophes, or vice versa), then any
    // remaining non-literal construct token is a violation.
    const stripped = m[1].replace(/'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"/g, '')
    const violations = [
      ['+', 'string concatenation (BinaryExpression)'],
      ['`', 'template literal'],
      ['${', 'template interpolation'],
      ['(', 'function call'],
      ['...', 'spread'],
    ].filter(([tok]) => stripped.includes(tok))
    violations.length === 0
      ? pass(`R meta-purity: ${file} meta is a pure literal`)
      : fail(
          `R meta-purity: ${file} meta contains ${violations.map(([, why]) => why).join(', ')} — the Workflow runtime will reject the script at dispatch`,
        )
  }
}

// ---------------------------------------------------------------------------
// Case FO — intake-fanout.mjs: the production body /intake's Explore stage dispatches. A lens
// writer, then five lenses, every dispatch and retry on the `reasoning` token. Nothing checks a
// claim inside the workflow, so every claim a lens made reaches the pool, unverified, for the
// interviewer to check from its pointer. One retry, on `reasoning`; a lens dead after it makes
// the run partial; the ceiling, a failed lens writer and an exhausted budget each return the
// failed form; modelOverrides and tierMap still retarget the dispatches.
// ---------------------------------------------------------------------------
console.log('── Case FO: intake-fanout.mjs every claim unverified, the reasoning tier, one retry, failure forms')
{
const runFanout = makeRunner(join(HERE, 'intake-fanout.mjs'))
const ARGS = { issue: 42, issueBody: 'Add a status route.' }
const WRITER_OUT = reviewBlock({
  angles: [1, 2, 3, 4].map((i) => ({ key: `angle-${i}`, job: `ANGLE ${i}. Read the caller.` })),
  premortem: 'PRE-MORTEM. It shipped and failed.',
})
const claim = (key, n) => ({ claim: `${key} claim ${n}`, pointer: `src/a.ts:${n}`, observed: `line ${n}`, measured_under: 'node 20', kind: 'probed-fact' })
const lensOut = (key, n = 2) => reviewBlock({ claims: Array.from({ length: n }, (_, i) => claim(key, i + 1)) })
const keyOf = (label) => label.replace(/^lens:| \(.*\)$/g, '')
const RESULT_KEYS = 'events,issue,lenses,pool,reason,status'

// A fake agent routed by role; `handlers` override per role. Records every dispatch.
const fakeAgent = (handlers = {}) => {
  const calls = []
  const agent = async (prompt, opts) => {
    calls.push({ prompt, opts })
    const role = String(opts.agentType).split(':').pop()
    const h = handlers[role]
    if (h) return h(prompt, opts, calls)
    if (role === 'intake-lens-writer') return WRITER_OUT
    if (role === 'intake-lens') return lensOut(keyOf(opts.label))
    throw new Error(`unexpected agent ${opts.agentType}`)
  }
  return { agent, calls }
}
const go = (agent, args = ARGS, budget = undefined) => runFanout(agent, parallel, pipeline, args, noop, noop, budget)
const byRole = (calls, re) => calls.filter((c) => re.test(c.opts.agentType))
const triesOf = (calls, key) => byRole(calls, /intake-lens$/).filter((c) => keyOf(c.opts.label) === key).map((c) => c.opts.model)

// --- A: every claim of every lens reaches the pool, unverified, evidence only ---
{
  const { agent, calls } = fakeAgent({ 'intake-lens': (prompt, opts) => lensOut(keyOf(opts.label), keyOf(opts.label) === 'premortem' ? 8 : 2) })
  const r = await go(agent)
  ok('FO A status complete with five lenses', r.status === 'complete' && r.lenses.length === 5, JSON.stringify(r.lenses))
  const roles = [...new Set(calls.map((c) => String(c.opts.agentType).split(':').pop()))].sort().join(',')
  ok('FO A only the lens writer and the lenses are dispatched', roles === 'intake-lens,intake-lens-writer', roles)
  ok('FO A every claim of every lens is in the pool, the pre-mortem cut at 6 (4 x 2 + 6)', r.pool.length === 14, `${r.pool.length} items`)
  ok('FO A each angle keeps both of its claims', [1, 2, 3, 4].every((i) => r.pool.filter((p) => p.angle === `angle-${i}`).length === 2))
  ok("FO A every pool item is status 'unverified'", r.pool.length > 0 && r.pool.every((p) => p.status === 'unverified'), JSON.stringify(r.pool.map((p) => p.status)))
  const keys = [...new Set(r.pool.map((p) => Object.keys(p).sort().join(',')))]
  ok('FO A every pool item carries exactly the six evidence fields and its status', keys.length === 1 && keys[0] === 'angle,claim,kind,measured_under,observed,pointer,status', keys.join(' | '))
  const p = r.pool[0] || {}
  ok('FO A a pool item carries the claim as the lens wrote it',
    p.claim === 'angle-1 claim 1' && p.pointer === 'src/a.ts:1' && p.observed === 'line 1' && p.angle === 'angle-1' && p.kind === 'probed-fact' && p.measured_under === 'node 20',
    JSON.stringify(p))
}

// --- B: the reasoning tier for every dispatch, and the result shape ---
{
  const { agent, calls } = fakeAgent()
  const r = await go(agent)
  const models = calls.map((c) => `${c.opts.label}=${c.opts.model}`)
  ok('FO B with no config the lens writer and every lens run on opus', calls.length === 6 && calls.every((c) => c.opts.model === 'opus'), models.join(','))
  ok('FO B the result has no refuter field', Object.keys(r).sort().join(',') === RESULT_KEYS, Object.keys(r).sort().join(','))
  const lensKeys = [...new Set(r.lenses.map((l) => Object.keys(l).sort().join(',')))]
  ok('FO B each lens entry is key, model, status and claims only', lensKeys.length === 1 && lensKeys[0] === 'claims,key,model,status', lensKeys.join(' | '))
  eq('FO B each lens entry records its model and its claim count', r.lenses.map((l) => [l.key, l.model, l.status, l.claims]), [
    ['angle-1', 'opus', 'ok', 2],
    ['angle-2', 'opus', 'ok', 2],
    ['angle-3', 'opus', 'ok', 2],
    ['angle-4', 'opus', 'ok', 2],
    ['premortem', 'opus', 'ok', 2],
  ])
}

// --- B2: what every agent is grounded in ---
{
  const { agent, calls } = fakeAgent()
  await go(agent, { ...ARGS, checkouts: [{ path: '/w/fe', role: 'The admin frontend that calls this backend' }], protocol: ['/s/plan-interview/SKILL.md', '/s/interviewing-baseline/SKILL.md'] })
  const { agent: alone, calls: aloneCalls } = fakeAgent()
  await go(alone)
  for (const [when, cs] of [['with checkouts', calls], ['without checkouts', aloneCalls]]) {
    const all = byRole(cs, /intake-lens-writer$/).length === 1 && byRole(cs, /intake-lens$/).length === 5
    ok(`FO B2 ${when}, every agent is told the ticket's repo is the checkout of its working directory`, all && cs.every((c) => c.prompt.includes('The repo the ticket targets is the checkout of your working directory.')))
    ok(`FO B2 ${when}, every agent is told to read only the named checkouts and never modify them`, all && cs.every((c) => c.prompt.includes('Read code ONLY in those checkouts. Never modify them.')))
  }
  ok('FO B2 every agent is handed the consumer checkout', calls.every((c) => c.prompt.includes('The admin frontend that calls this backend is the checkout /w/fe')))
  ok('FO B2 every agent is handed the protocol text', calls.every((c) => c.prompt.includes('/s/plan-interview/SKILL.md and /s/interviewing-baseline/SKILL.md')))
  const w = byRole(calls, /intake-lens-writer/)[0]
  ok("FO B2 the lens writer's build rules check claims at the interviewer and mix no models", w && /Check, don't trust\. The interviewer checks each claim from its pointer/.test(w.prompt) && !/Mixing models|refut/i.test(w.prompt))
  const lens = byRole(calls, /intake-lens$/)
  ok('FO B2 every lens is asked for a pointer the interviewer can open or run', lens.length === 5 && lens.every((c) => c.prompt.includes('Every claim needs a pointer the interviewer can open or run')) && !lens.some((c) => /refuter/i.test(c.prompt)))
}

// --- B3: the knowledge source reaches the lens writer only ---
{
  const KS = 'Provider: <plugin>:<provider-agent>\n\n    Audit rows are retained.\n\n    Sources:\n    - <kb-page>'
  const { agent, calls } = fakeAgent()
  const r = await go(agent, { ...ARGS, knowledgeSource: KS })
  const w = byRole(calls, /intake-lens-writer/)
  ok('FO B3 the lens writer is handed the knowledge source answer whole', w.length === 1 && w[0].prompt.includes(KS))
  const leaked = calls.filter((c) => !/intake-lens-writer/.test(c.opts.agentType) && /Audit rows are retained|kb-page|knowledge source/i.test(c.prompt))
  ok('FO B3 no lens sees it', r.status === 'complete' && calls.length > 1 && leaked.length === 0, leaked.map((c) => c.opts.label).join(','))
  const { agent: plain, calls: plainCalls } = fakeAgent()
  await go(plain)
  ok('FO B3 without one, the writer prompt carries no knowledge-source block', !/knowledge source/i.test(byRole(plainCalls, /intake-lens-writer/)[0].prompt))
}

// --- C: a lens that dies once is retried once, on opus ---
{
  let died = false
  const { agent, calls } = fakeAgent({
    'intake-lens': (prompt, opts) => {
      if (keyOf(opts.label) === 'angle-1' && !died) {
        died = true
        throw new Error('safeguard block')
      }
      return lensOut(keyOf(opts.label))
    },
  })
  const r = await go(agent)
  const a1 = r.lenses.find((l) => l.key === 'angle-1')
  ok('FO C the blocked lens recovered on its retry, on opus', r.status === 'complete' && a1 && a1.status === 'ok' && a1.model === 'opus', JSON.stringify(a1))
  ok('FO C its first attempt and its retry both ran on opus', triesOf(calls, 'angle-1').join(',') === 'opus,opus', triesOf(calls, 'angle-1').join(','))
  ok('FO C its claims reach the pool', r.pool.filter((p) => p.angle === 'angle-1').length === 2)
}

// --- C2: an override that names a model the account cannot reach retries on reasoning ---
{
  const { agent, calls } = fakeAgent({
    'intake-lens': (prompt, opts) => {
      if (opts.model === 'fable') throw new Error('model not available')
      return lensOut(keyOf(opts.label))
    },
  })
  const r = await go(agent, { ...ARGS, config: { reviewers: { modelOverrides: { 'intake-lens': 'fable' } } } })
  ok('FO C2 every lens tried the override first, then opus, and no third time', ['angle-1', 'angle-2', 'angle-3', 'angle-4', 'premortem'].every((k) => triesOf(calls, k).join(',') === 'fable,opus'), byRole(calls, /intake-lens$/).map((c) => c.opts.label + '@' + c.opts.model).join(','))
  ok('FO C2 the run completes, each lens recorded on opus', r.status === 'complete' && r.lenses.every((l) => l.status === 'ok' && l.model === 'opus'), JSON.stringify(r.lenses))
  ok('FO C2 no claim is lost (pool 10)', r.pool.length === 10, `${r.pool.length} items`)
}

// --- C3: modelOverrides and tierMap still retarget the dispatches ---
{
  const { agent, calls } = fakeAgent()
  await go(agent, { ...ARGS, config: { reviewers: { modelOverrides: { 'intake-lens': 'code' } } } })
  const lens = byRole(calls, /intake-lens$/)
  ok('FO C3 an intake-lens override (a tier) retargets every lens', lens.length === 5 && lens.every((c) => c.opts.model === 'sonnet'), lens.map((c) => c.opts.model).join(','))
  ok('FO C3 and leaves the lens writer on opus', byRole(calls, /intake-lens-writer/).every((c) => c.opts.model === 'opus'))
  const { agent: tm, calls: tmCalls } = fakeAgent()
  await go(tm, { ...ARGS, config: { reviewers: { tierMap: { reasoning: 'sonnet' } } } })
  ok('FO C3 a tierMap entry for reasoning retargets the writer and every lens', tmCalls.length === 6 && tmCalls.every((c) => c.opts.model === 'sonnet'), tmCalls.map((c) => c.opts.model).join(','))
  let died = false
  const { agent: tr, calls: trCalls } = fakeAgent({
    'intake-lens-writer': () => {
      if (!died) {
        died = true
        throw new Error('transient')
      }
      return WRITER_OUT
    },
  })
  await go(tr, { ...ARGS, config: { reviewers: { tierMap: { reasoning: 'sonnet' } } } })
  const wt = byRole(trCalls, /intake-lens-writer/).map((c) => c.opts.model).join(',')
  ok('FO C3 and the retry follows the retargeted reasoning tier', wt === 'sonnet,sonnet', wt)
}

// --- D: a lens dies twice ---
{
  const { agent, calls } = fakeAgent({
    'intake-lens': (prompt, opts) => {
      if (keyOf(opts.label) === 'angle-1') throw new Error('safeguard block')
      return lensOut(keyOf(opts.label))
    },
  })
  const r = await go(agent)
  ok('FO D a dead lens makes the run partial, not failed', r.status === 'partial' && /1 of 5/.test(r.reason), `${r.status} ${r.reason}`)
  const a1 = r.lenses.find((l) => l.key === 'angle-1')
  ok("FO D the dead lens is listed as status 'failed' with no claims", a1 && a1.status === 'failed' && a1.claims === 0, JSON.stringify(a1))
  ok('FO D the dead lens was tried twice, both on opus, and no third time', triesOf(calls, 'angle-1').join(',') === 'opus,opus', triesOf(calls, 'angle-1').join(','))
  ok('FO D the other lenses still fill the pool (4 x 2)', r.pool.length === 8, `${r.pool.length} items`)
}

// --- D2: a lens that returns no parseable block twice fails too ---
{
  const { agent } = fakeAgent({
    'intake-lens': (prompt, opts) => (keyOf(opts.label) === 'premortem' ? 'I looked around but wrote no block.' : lensOut(keyOf(opts.label))),
  })
  const r = await go(agent)
  ok('FO D2 an unparseable lens fails after its retry, and the run is partial', r.status === 'partial' && r.lenses.find((l) => l.key === 'premortem').status === 'failed', JSON.stringify(r.lenses))
}

// --- E: the lens writer dies once and recovers on its retry ---
{
  let died = false
  const { agent, calls } = fakeAgent({
    'intake-lens-writer': () => {
      if (!died) {
        died = true
        throw new Error('transient')
      }
      return WRITER_OUT
    },
  })
  const r = await go(agent)
  const wt = byRole(calls, /intake-lens-writer/).map((c) => c.opts.model).join(',')
  ok('FO E the writer recovers on one retry, on opus', r.status === 'complete' && wt === 'opus,opus', `${r.status} ${wt}`)
}

// --- E2: every lens fails ---
{
  const { agent } = fakeAgent({ 'intake-lens': () => { throw new Error('safeguard block') } })
  const r = await go(agent)
  ok('FO E2 every lens failing fails the run, lenses still listed', r.status === 'failed' && /every lens failed/.test(r.reason) && r.lenses.length === 5 && r.pool.length === 0, JSON.stringify(r))
}

// --- F: the whole-run ceiling ---
{
  const { agent } = fakeAgent({ 'intake-lens-writer': () => new Promise(() => {}) })
  const r = await go(agent, { ...ARGS, ceilingMs: 30 })
  ok('FO F the ceiling returns the failed form with an empty pool', r.status === 'failed' && /exceeded/.test(r.reason) && r.pool.length === 0, JSON.stringify(r))
}

// --- G: the lens writer fails ---
{
  const { agent } = fakeAgent({ 'intake-lens-writer': () => 'no block' })
  const r = await go(agent)
  ok('FO G a writer with no usable jobs fails the run', r.status === 'failed' && /lens writer/.test(r.reason), r.reason)
}

// --- H: budget exhausted ---
{
  const { agent, calls } = fakeAgent()
  const r = await go(agent, ARGS, makeBudget(1000, 0))
  ok('FO H an exhausted budget fails before any dispatch', r.status === 'failed' && calls.length === 0, `${calls.length} dispatches`)
}

// --- I: the failed form has the result's shape, with no refuter field ---
{
  const { agent } = fakeAgent({ 'intake-lens-writer': () => 'no block' })
  const r = await go(agent)
  ok('FO I the failed form carries the same fields and no refuter', Object.keys(r).sort().join(',') === RESULT_KEYS, Object.keys(r).sort().join(','))
}

}

console.log(`\n[runtime-shim-selftest] ${PASS} passed, ${FAIL} failed`)
process.exit(FAIL)
