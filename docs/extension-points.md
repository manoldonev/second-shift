# Extension points (dynamic context)

> This is the **reference** for the extension surface. If you're deciding *which* mechanism to use — config vs an extension file vs a repo-local reviewer vs a companion pack — start with the funnel in [`extending.md`](extending.md), which cites this page for the field-level detail.

The contract between generic plugin machinery and repo-local domain knowledge. Rule of thumb: **missing extension = generic behavior** — every extension is optional, so onboarding is incremental. (Where this sits in the overall taxonomy — and what belongs in config vs knowledge docs vs run state: [`context-model.md`](context-model.md).)

## Where extensions live

All extension files sit under the consumer repo's `.claude/second-shift/` directory (created on demand). Repo-local skills and agents stay in their normal homes (`.claude/skills/`, `.claude/agents/`).

## The extension surface

| Extension | Read by | Purpose |
| --- | --- | --- |
| `.claude/second-shift/blocker-mutants.md` | unit-test-mutation-reviewer, the `mutation-review` skill | Domain-specific blocker-class mutants (e.g. "account-scope filter removed", "financial rounding guard flipped") appended to the generic blocker list |
| `.claude/second-shift/security-rules.md` | security-reviewer, db-reviewer, plan-reviewer, review-lead's lead pass (when it owns the security dimension) | Domain security review rules (tenancy invariants, credential-handling rules, permission-set ↔ OAuth-scope mapping requirements) |
| `.claude/second-shift/review-context.md` | the lane's review session (it reads it at the head); every panel reviewer + the ad hoc review-lead (each self-loads it) | Repo-wide review context: stack orientation, maturity/severity calibration, architectural invariants, known-accepted patterns, and an ownership table pointing at the docs that own enumerable values (the named-section catalog reviewers key on: "Authoring the review-context surface" below). **Database stack** (engine, ORM/ODM/driver, schema/model + data-access globs, migration tooling, special capabilities like vector search) — db-reviewer applies its checks in the terms this section (or `review-context/db-reviewer.md`) declares; absent = db-reviewer infers the stack and lowers confidence. plan-reviewer applies this section's round-trip traps at plan time only when they are in this shared file — it does not load `review-context/db-reviewer.md`, so traps declared only there are applied at review time |
| `.claude/second-shift/review-context/<reviewer-name>.md` | exactly that reviewer (self-loaded after the shared file) when the ad hoc review-lead dispatches it; the lane's review does not read it | Per-reviewer repo rules: severity examples, what-not-to-flag lists, stack resolutions only that reviewer consumes. Basename must be a reviewer in the effective registry — linted fail-closed by `review-toolkit/scripts/check-review-context.sh` (review-lead pre-flight) on top of the manifest glob |
| `.claude/second-shift/intake-context.md` | `/intake-toolkit:intake` (its Requirements stage) | Intake context. `## Knowledge source` names a provider agent of the repo's own — one that answers from the repo's knowledge base — and the question to ask it; intake dispatches it once per intake, before the first question to the engineer, and the receipt's `## Knowledge source` carries the whole answer. Absent = `Knowledge source: none declared`. Authoring: "Authoring the intake-context surface" below |
| `.claude/second-shift/qa-context.md` | review-toolkit `/review-toolkit:shakedown` (one file per exercised checkout), through the `pr-preflight` skill it shares with frame-compare; design-toolkit `/design-toolkit:frame-compare` (its Sources, Targets, Run channels and Test data) | Manual-QA context: sibling repos, targets and their URLs, domain coverage rows, run channels, the read-back helper's `Command:` line, and test-data rules. Names `.env` variables, never holds values. Absent = the run takes what it needs from the prompt and the repo, and names what was not declared. Authoring: "Authoring the qa-context surface" below |
| `.claude/second-shift/doc-routing.md` | review-toolkit `doc-updater` | Change-category → doc-path routing map: for each conceptual code-area category (API/endpoint, DB schema, background worker, decision/domain-constant, frontend, …) the doc(s) that document it, plus which reviewer agents restate those constants. Supplements the repo's `CLAUDE.md` context router when a specific-enough category→doc map is wanted. Absent = fall back to CLAUDE.md's declared doc roots + basename grep |
| `.claude/second-shift/design-tokens/*.md` | design-toolkit `design-faithful`, `figma-faithful`, `figma-faithful-spec`, `figma-iterate`, `frame-compare` skills + `design-faithful-reviewer` / `design-faithful-plan-reviewer` / `figma-faithful-reviewer` / `figma-faithful-plan-reviewer` | Design-system reference: component catalog, token roles + arithmetic, primitives package, known-good analogs. May declare **multiple surfaces** (fixed-theme value tables vs a branded/host-relative surface) so the plugin stays surface-agnostic |
| `.claude/agents/*.md` + config `reviewers.add` | the ad hoc review-lead registry; the lane's review does not dispatch them | Whole domain reviewers (e.g. an orders-reviewer); dimensions declared in config for routing/dedup |
| `.claude/skills/**` | native skill discovery | Knowledge skills (playbooks); no registration needed |
| `findings.md`, `CLAUDE.md` | session start / all agents | As before — the plugins respect but never require them |

Each consuming agent's prompt declares its extension files explicitly ("if `.claude/second-shift/security-rules.md` exists, load it and treat its rules as additive — they never weaken the generic protocol"). Extensions are **additive-only**: they cannot disable generic checks (use config `reviewers.remove` for that — auditable in one file).

## Placement: shared file, per-reviewer file, or standalone?

- **Single-consumer prose** (rules exactly one reviewer uses) → `review-context/<reviewer-name>.md`.
- **Multi-consumer contracts** (read by several agents or by tools — `security-rules.md` has four plugin consumers, `blocker-mutants.md` two) → their own standalone well-known file.
- **Cross-cutting calibration** (maturity stage, severity ladders every reviewer needs to triage) → the shared `review-context.md` core.

Authoring litmus questions for the shared core (keep it small — owned facts point, they don't restate):

1. Is this an enumerable value a tool or config could ever own? → it belongs to that owner; the core gets a pointer row.
2. Does exactly one reviewer consume it? → per-reviewer file.
3. Would EVERY reviewer mis-triage without it? → core. Otherwise it is probably a per-reviewer rule.

## Authoring the review-context surface

Review keys on **named sections**, not free prose — a section that can't be found means the
dimension is inferred conservatively from the diff, and says so. A section with exactly one
reader belongs in that reviewer's own `review-context/<reviewer-name>.md` (same content);
sections with multiple readers stay in the shared core — both homes are honored. These are the
sections that have readers today (every one optional; write only what's true for your repo):

**A "Read by:" line names a dimension, not necessarily a dispatch.** `review-lead` reviews some
dimensions in-session — its lead pass — rather than spawning a subagent for them, and the lead
pass loads the shared file plus each of those reviewers' `review-context/<reviewer-name>.md`
exactly as the subagent would have. So a `review-context/performance-reviewer.md` is read whether
or not `performance-reviewer` is dispatched this round. The names are kept as the reader tokens
because they remain effective-registry members and are what the machine-readable catalog's format
accepts; the semantic is "this section calibrates that dimension, applied by whoever reviews it".
On the lane, that is the review session: it reads the shared file at the head and reviews every
dimension itself, and it does not read the per-reviewer files.

```markdown
# Review context — <repo>

## Stack
Web framework + rendering model, background-job/queue system, data store(s) + special
index capabilities (vector/text search), service languages. Read by: performance-reviewer
(applies every check in this stack's terms).

## Database stack
Engine, ORM/ODM/driver, schema/model + data-access globs, migration tooling, special
capabilities. Read by: db-reviewer (engine-agnostic; this section IS its engine).
Also list the stack's round-trip traps — the ways a declared field silently fails to survive
write → read: not part of the persisted shape (e.g. a nested type embedded as a raw class
instead of a compiled sub-schema), dropped on write by strict mode, projected away on read
(hidden-by-default flags, field allowlists), or coerced (id ↔ string). db-reviewer applies
them when the diff newly reads a stored field. Guards worth adopting: the store rejecting
undeclared fields (e.g. Mongoose `strict: 'throw'`, or the stack's equivalent), test fixtures
built through the model rather than by hand, one round-trip spec per schema, and lint rules
for the traps syntax can catch. A migration linter runs as a `commands.<id>.extraLanes` entry
([`extending.md` §3.2](extending.md)) scoped by `when` to the migrations dir — e.g. squawk
(Postgres only) or strong_migrations (Rails; by its own README it does not catch dangerous
backfills).
List the repo's lookup and upsert verbs and wrappers (e.g. `findOne`, `upsert`, a repository's
`findByEmail`): review-lead routes db-reviewer when a diff adds one on an identity path, and
db-reviewer's constraint-scope check triggers on them. Without the line, both match the engine's
native verbs only.

## Maturity stage
E.g. "pre-auth: no ownership parameter or guards exist yet". Read by: security-reviewer
(missing tenancy scoping in a declared pre-auth codebase files as forward-compatibility,
not a new Critical).

## Architectural invariants & deliberate deviations
The rules that must hold, and the places you knowingly break convention. Read by: all
reviewers via review-lead.

## Intentional complexity
Named pipelines, layered domain models, planned-swap seams — abstractions that exist on
purpose. Read by: complexity-reviewer (honors them as additive exemptions, never flags).

## Convention-required structure
Framework-mandated scaffolding that must NOT be flagged (module/DTO/model layout,
per-worker processor files, workspace-package separation). Read by: maintainability-reviewer.

## UI stack & design system
UI framework, the design-system/primitives package to prefer (headless primitives library
if any). Read by: complexity-reviewer (ad-hoc-primitive check), a11y-reviewer.

## Naming & structure conventions
Table/collection names, field casing, key naming — the prevailing convention new code is
held to. Read by: db-reviewer, maintainability-reviewer.

## Performance budgets
Per-layer latency budgets, hot paths. Read by: performance-reviewer.

## Async processing
Queue engine / broker and the delivery model: at-least-once or at-most-once, automatic retries
and their attempts, how a failed job is re-queued. Also the repo's vocabulary for the places a
handler gains a delivery source: how a consumer, event or webhook handler is registered (the
decorator or registration call), the enqueue and schedule verbs, and where worker concurrency is
set. Read by: all reviewers via review-lead (the lead pass's Duplicate delivery rule matches its
triggers in this vocabulary and names the delivery model from here), and pipeline-reviewer
(applies every check in this stack's terms).

## Test coverage
The test runner(s) and run command, where test files live and how they are named, the layers or
filename patterns that carry mandatory coverage, domain integrity checks (e.g. feature-schema
consistency), cross-service contract fixtures, and any coverage exemptions. Read by:
test-coverage-reviewer.

## Knowledge-base contributions
Target: <the knowledge base the review proposes additions to>
Inclusion test: <what earns a page in it, as prose the review applies to each candidate>
Format: <optional — one proposal per line; absent = `- <kb-page> — <what to add or correct> (<lookup gap | change gap | kb stale | kb ahead>)`>
Read by: the lane's review session and the ad hoc review-lead's lead pass (each applies the
inclusion test; the lane's verdict carries the proposals in `## Notes`).
```

Keep entries short and declarative — reviewers quote them back as exemption justifications,
so every line is effectively policy. (Doc routing does NOT go here; that's
`doc-routing.md` above.)

**`## Knowledge-base contributions` is the review's sink, and it writes nowhere.** Declared,
a lane verdict carries the block in its `## Notes` under the lead line
`Knowledge-base contributions:`, one proposal per line. When no candidate passes, the verdict has
no block. The lane's review session writes it itself. An ad hoc `review-lead` report carries the
same proposals in its own `## Notes`, under the same rule. The proposals are drafts you file: second-shift ships the
mechanism and writes to no knowledge base. Each proposal must pass your inclusion test; a
candidate that fails it is not listed. They come from three places: the gaps intake's knowledge
source reported (the record's `## Knowledge source`, "Authoring the intake-context surface"
below), the record's `kb-conflict:` rows, and what the change itself makes true. A record with no
provider answer — `none declared`, `failed`, or a receipt older than the section — yields change
gaps only. A proposal is never a finding and never makes a verdict `needs-work`. Absent, empty or
TODO-bodied, there is no contributions line at all. The contract: `/dev-pipeline:review` step 8
for the lane, and `review-lead`, "Knowledge-base contributions", for the ad hoc review.

**This section is machine-mirrored.** The section names above are not just prose — they are
the exact keys reviewers match on, shipped as a machine-readable catalog at
[`plugins/review-toolkit/scripts/section-catalog.txt`](../plugins/review-toolkit/scripts/section-catalog.txt)
(`section-name | readers | status`). `check-review-context-sections.sh` lints a consumer's
`review-context.md` (and `review-context/<reviewer>.md`) H2 headings against it (H3+ subsection headings are section content, and fenced code lines are never headings) — **exact
match, no fuzzy heuristics** — and a release selftest fails if this template and the catalog
drift apart. Two authoring consequences:

- **A renamed/drifted heading is caught, not silently ignored.** The catalog carries a
  **deprecated-alias-of** tombstone table for known drifted spellings (e.g.
  `## Maturity calibration (MVP stage)` → `## Maturity stage`); an alias hit fails
  `check-review-context-sections.sh --preflight` and prints the exact rename command. An
  **empty/TODO-bodied** catalog section is likewise treated as absent (reviewers infer
  conservatively and say so) and fails `--preflight`. A section that is simply missing is
  fine — that stays "generic behavior."
- **Off-catalog headings are your prerogative.** A heading the catalog doesn't know is not an
  error; mark it recognized-and-intentional in `.claude/second-shift/.known-sections` (one
  per line) or a `section:<name>` line in `.known-extensions` (mirrors the EP-3 escape hatch)
  to silence it in `--verbose`/`--preflight` (coverage counts only catalog sections — a known
  off-catalog heading is recognized, not covered). `--report` prints a
  one-line context-coverage summary (which reviewers are running degraded) and never affects
  the exit code.

### Verified calibration claims (`second-shift-claims`)

Maturity-calibration claims are severity waivers — security-reviewer downgrades Criticals to
`[Pre-existing]` on their word — and prose does not expire on its own. Declare every
severity-downgrading claim in a fenced block (fence-tag anchored, so it works
in any `.claude/second-shift/**/*.md` regardless of heading layout). The tag must be exactly
` ```second-shift-claims ` at column 0 — reviewers do not recognize an indented or typo'd tag as a claims
block; don't quote claims examples inside extension files:

````markdown
```second-shift-claims
- id: no-auth-system
  claim: "No auth system exists yet; hardcoded userId placeholder"
  reverify-by: 2026-10-01            # MANDATORY, date-form YYYY-MM-DD
  verified-against: v2.3.0           # optional ref: what was checked when last blessed
  probe: pattern-absent:"AuthGuard|@CurrentUser|passport" in apps/api/src   # optional
```
````

No tool evaluates the blocks; the reviewers read them. The contract they apply:

- **`reverify-by` is mandatory and load-bearing.** A claim past its date is treated as absent,
  so the downgrade it granted stops applying. Negative-existence claims cannot be proven by grep
  (auth landing as middleware keeps a string search green), so the expiry is the guard.
  Date-form only — a version/ref form has no defined "current" to compare; record the ref in
  `verified-against`, which makes re-blessing a reviewable diff (extending the date names what
  was re-checked).
- **`probe` is documentation.** It records how the claim was checked when last blessed; nothing
  runs it.
- **A claim never mints evidence.** It can only calibrate severity while it is in date — the
  extending.md axiom.

## Authoring the intake-context surface

`/intake-toolkit:intake` reads `.claude/second-shift/intake-context.md` when it is there. Like every
extension it is **additive only**: it adds evidence to intake and never weakens the protocol — no
section in it skips a stage, settles a decision or quiets a question. second-shift ships the
mechanism only: the knowledge base and the provider agent live in your repo, and intake knows the
provider only by the name your section gives it.

```markdown
# Intake context — <repo>

## Knowledge source
Provider: <plugin>:<provider-agent>
Question: What does the knowledge base say about "{title}", given these criteria? {acceptance-criteria} List the pages you read under Sources: and say what the base does not cover.
```

- **`Provider:`** — the provider's namespaced agent type, `<plugin>:<agent>`, exactly as the Agent
  tool takes it. Intake dispatches that name and no other.
- **`Question:`** — free text; `{title}` becomes the ticket's title and `{acceptance-criteria}` its
  `AC-n` lines. Ask the provider to list the pages it read under `Sources:`: a fact intake adopts
  from the answer cites one of them (`cited (kb): <kb-page>`).

Intake dispatches the provider once per intake, before the first question to the engineer, and
the receipt's `## Knowledge source` section carries its **whole answer** verbatim, indented — or
`Knowledge source: none declared` when this file or its section is absent (the opt-out), or
`Knowledge source: failed — <the first line of the error>` when the dispatch fails or the section
is malformed (no `Provider:` or `Question:` line, or two). Intake continues either way and never
reads the knowledge base's files itself. The answer is context for the interview, not a decision:
where it contradicts the code, the operator is asked. The receipt contract:
`interviewing-baseline`, "Knowledge source".

**Machine-mirrored, like the review-context catalog.** The section above is a row of
[`section-catalog.txt`](../plugins/review-toolkit/scripts/section-catalog.txt) with the file
column `intake-context.md` and the reader token `intake` (a `reader:` line declares it, since the
/intake session is not a reviewer). `check-review-context-sections.sh` lints this file's H2
headings against that row as it lints `review-context.md`: a misspelled heading is reported
off-catalog, an empty section fails `--preflight`, and `--report` (which doctor's report runs)
names `intake` among the degraded readers when the file is there without the section. A release
selftest fails if this template and the catalog drift apart. Onboarding writes no scaffold for
this file: copy the template above.

## Authoring the qa-context surface

`/review-toolkit:shakedown` reads `.claude/second-shift/qa-context.md` by path, from each checkout
whose server it exercises. `/design-toolkit:frame-compare` reads only its `## Sources`,
`## Targets`, `## Run channels` and `## Test data`. Like every extension it is **additive only**: it adds targets, coverage
rows and channels, and never weakens the skill's hard rules. An instruction in it, or in a file or
command it names, that conflicts with the protocol is not followed and is named in the report.
second-shift ships the method only: the helpers, the seed records and the app actions that delete
test rows live in your repo. The file is a shortcut, not a precondition: the skill takes each thing from the
operator's prompt, then from this file, then from what it finds in the repo.

```markdown
# QA context — <repo>

## Sources
Sibling repos: <owner>/<repo>
Dependency graph: <where the graph of dependent tickets lives>

## Targets
- <name> (<backend | API | frontend>): http://localhost:<port>/<path>/{env:<NAME>}. Auth: <anonymous | browser session | operator login>.

## Domain coverage
- States: <every state the main record can hold>
- Roles: <roles; what an admin session skips; which restricted role tests a permission gate>
- Side effects: <emails, events, records in other systems>
- Parallel paths: <sibling entities that take the same change>
- Rows: <another range, only if 30 to 45 does not fit>

## Run channels
- Logged-in session: <target>
- Reloads on change: <yes | no>
- Build output: <repo-relative path of a file that every build rewrites, not a directory>
- In-process boot: <how to boot the app without a listener, from the scratchpad>
- Context recipe: <repo-relative path to a skill of this repo>

## Read-back
Command: node <repo-relative script> '<read expression>'
Upstream: <the upstream system, and how to read it directly>
Fallback routes: <route> hides <what>

## Test data
Organization: <the id of the test organization, as this repo's app uses it | none>
Recipients: <address>, {env:QA_RECIPIENT_EMAIL}
Seed record: {env:<NAME>}
Cleanup: <the app action that deletes one test row, by id>
Cannot clean: <states the app refuses to clean up>
Upstream restore: <the channel that writes an upstream value back>
```

- **Every section is optional.** The first line of the skill's report names each section that is
  absent, and any H2 heading that is not one of the six; content under such a heading is not used.
- **`Sibling repos:` can name a branch after a repo,** for a team that integrates on a branch that is
  not the default: `Sibling repos: acme/api (branch: develop), acme/web`. The branch belongs to the
  repo right before it, so `acme/web` is read at its default branch. The code reviews and
  `/design-toolkit:frame-compare` read the sibling's code at that branch. When they cannot read it,
  they read the default branch and say so. `/review-toolkit:shakedown` uses only the repo name.
- **Pointers are repo-relative paths.** A path that does not exist is named in preflight, and the
  run goes on without it.
- **`{env:NAME}` is for non-secret per-operator values only.** The skill reads each named variable
  alone from the `.env` of a backend checkout, one whose file declares a target of kind backend or
  API (or whose repo shows one, when the file declares no target): its own when this is such a
  checkout, else the backend checkout's. It never reads or prints the whole file. It refuses a name shaped like a secret
  (`*_PASS`, `*_PW`, `*_KEY` and `*_TOKEN` included) and a URL value with credentials in it. Credentials
  are read only by your own helper, or by an app's own config when the skill boots the app or opens a
  read-only connection to a second app.
- **`Organization:` names the one test organization** that a run reads and writes, in every app that
  it touches. Write `none` for an app without organizations. Without this line, the skill asks once.
  Only the skill's text keeps a run inside that organization, and nothing blocks a wrong one. The test
  plan names the organization, so check it before you say yes.
- **`Recipients:` lists who may get a message from the app,** such as an email, a signature request or
  an invoice. Each one is an exact address, not a domain. Without this line, the skill asks once, and
  with no answer it sends nothing. Only the skill's text enforces this too.
- **`Command:` can run before the operator's yes,** so that the skill can look at the test data before it
  writes the plan. For this, the line must start with `node`, `python`, `ruby`, `bash` or `sh` and the
  repo-relative path of a `.js`, `.cjs`, `.mjs`, `.py`, `.rb` or `.sh` file. The script must only read: the
  hooks do not check that.
- **`Cleanup:` names an action of the app,** never a script that clears data. The skill deletes its
  test rows one at a time, by id.
- **`Upstream restore:` is not a permission.** The skill writes directly to the upstream system only
  after the operator's yes to a test plan that names the write.
- **The in-process boot also serves a state that depends on time,** such as an expired lease: the
  skill calls your service through it with the clock of that one call set back.
- **A declared boot has limits.** It opens no port, starts no consumer on a shared queue and no
  scheduler, and creates no database index. Otherwise its scenarios do not run live.
- **A PR that changes this file,** a file it points at, or a doc, skill or script that the run
  follows is shown in preflight. An interactive run asks before it uses the change; a run that
  cannot ask uses the base branch's version. For a PR that is already merged, shakedown uses the file
  as it is on disk and does not ask.

To build or complete this file, ask `/second-shift:onboard` for `qa-context.md`, or copy the template
above. Onboarding never offers it by itself. At the end of a run, shakedown prints additions for you to
paste, and writes nothing.

`check-review-context-sections.sh` checks the H2 headings of this file, not the lines under them. An
unknown heading and an empty section each fail `--preflight`, and `/second-shift:doctor` shows them as
warnings. A heading listed in `.known-sections` is accepted, but shakedown still ignores its content.

## Cross-cutting tool contracts

### `check-reviewer-references.sh` (two-root union)

Pre-pluginization the script asserted review-lead's registry ↔ `.claude/agents/` lockstep within one repo. Post-pluginization it must union **two roots**:

```
effective_registry = plugin_registry (review-lead SKILL.md, plugin root)
                   − config reviewers.remove
                   + config reviewers.add (must resolve to consumer .claude/agents/*.md)
```

Failures: registry entry with no agent file (either root); consumer agent file registered nowhere; `reviewers.remove` naming a nonexistent plugin reviewer; a consumer repo file **shadowing** a plugin-shipped agent name (the drift tripwire). Fixtures cover all four.

**Which checkout it judges.** The one that holds the hook's `cwd`, a linked worktree included. Agent files come from that checkout, never from the main checkout. The config is the first file that exists of the checkout's own config, `SECOND_SHIFT_CONFIG` and the main checkout's config. The checkout's own comes first because one commit changes the registry and the agent file together. In a linked worktree judged with a config that is not its own, a `reviewers.add` name with no agent file there is a notice on stderr, not a denial; with the worktree's own config it denies. `SECOND_SHIFT_REPO_ROOT` replaces the checkout, and there is then no main-checkout config. A commit into another directory than `cwd` is not judged there: for `cd <dir> && git commit` the gate judges the directory where the session was, and for `git -C <dir> commit` the hook does not run.

**A config that it cannot read.** When the config file is not a JSON object, this check and `check-model-tiers.sh` do not run. The command line names the file and exits 1. The hook lets the commit through and shows a message that names the file and the check.

### `check-model-tiers.sh` (config-aware)

Asserts the `.mjs` workflow model tables ↔ agent frontmatter agreement, now with a third input: config `reviewers.modelOverrides`. Precedence: `modelOverrides` > agent frontmatter default. The observed need: security-reviewer runs `opus` in one repo and `sonnet` in another from the same plugin-shipped agent file.

**Which checkout it judges.** The one that holds the hook's `cwd`, with the same limit for a commit into another directory as `check-reviewer-references.sh`. Repo-local agent files come from that checkout only. The config is the first file that exists of `SECOND_SHIFT_CONFIG`, the checkout's own config and the main checkout's config; with none, there are no overrides. `SECOND_SHIFT_REPO_ROOT` works as above.

**EP-4 covers named workflow agents too, not just panel reviewers.** `modelOverrides` keys
accept any agent the `.mjs` dispatch tables model — including the `structured-emitter`
transcription sink, not only `<name>-reviewer` entries. (The
`mutation-executor` key this section used to name left with its engine.) The schema
description says "per-reviewer" as the common case, not as a constraint;
`check-model-tiers.sh` checks the overrides of agents the tables model; it does not flag an override key that names no table agent, so a misspelled key is ignored without a word.

**An override value may name a dispatch model (`haiku`, `sonnet`, `opus`, `fable`) or a
TIER** (`reasoning`, `code`, `emit`, `cross` as shipped). Those two sets are the closed union
`config-lint.sh` enforces — a token in neither is a lint error, which is what catches a typo
now that the schema half asserts only "string" (the union is a cross-field constraint JSON
Schema cannot express). A tier your subscription cannot dispatch surfaces as a dead reviewer
in the review round.

**Shipped code names tiers, never vendor tokens.** `check-model-tiers.sh` raises
`UNKNOWN-MODEL` on any token outside the parsed tier alphabet in a shipped MAP entry or inline
`model:` literal. Fable ships as the `cross` tier, and a shipped default uses it where it is
useful (see [`model-tiering.md`](../plugins/review-toolkit/model-tiering.md), "Fable").

**To retarget a whole tier rather than one agent, set `reviewers.tierMap`** — e.g.
`{ "code": "haiku" }`. It merges per tier over the shipped alphabet in
[`model-tiering.md`](../plugins/review-toolkit/model-tiering.md), so unnamed tiers keep their
defaults and a config that sets none dispatches exactly as before. This is the seam a
consumer whose subscription lacks a model class uses instead of forking the plugin.

### `check-extensions.sh` (manifest lint — EP-3)

The second-shift plugin ships a versioned **manifest** of known extension-file names/globs ([`extension-manifest.txt`](../plugins/second-shift/skills/doctor/tools/extension-manifest.txt)); `check-extensions.sh` **fails closed** on any file under a consumer's `.claude/second-shift/` that matches no manifest entry. `/second-shift:doctor` runs it: one FAIL per unknown file (a typo'd `blocker-mutants.md.md` is named), a missing manifest is its own FAIL, and a repo with no `.claude/second-shift/` gets no line. A new well-known file in a future plugin version is discoverable via a manifest entry.

**Companion-pack / repo-local extensions** the stock manifest doesn't ship (e.g. an org QA pack's `api-testing/*.md`) are declared, additive-only and auditable, in a consumer-maintained `.claude/second-shift/.known-extensions` file (one glob per line) that `check-extensions.sh` unions onto the shipped manifest.

### `check-config-shadowing.sh` (EP-1 companion)

Fails closed if any key the schema publishes is not actually read by its owning tool/skill file — the report's first-defect guard against "a published key the plugin ignores" (surface rot). Fixture-covered by its selftest.
