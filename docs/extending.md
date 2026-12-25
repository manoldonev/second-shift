# Extending second-shift

How to bend the pipeline to your repo, your org, and your domain **without forking it** — and how to tell, before you write a line, whether what you want is even an extension.

This is the funnel. The exhaustive field-by-field surface lives in [`extension-points.md`](extension-points.md) (the reference this doc cites) and [`config-schema.md`](config-schema.md); where each thing belongs in the layered model is [`context-model.md`](context-model.md). Start here.

## 1. The one rule

Everything below is one axiom:

> **Extensions ADD evidence or ADD work. They never MINT evidence, reinterpret it, or WAIVE a gate.**

A green run means every gate passed on its own terms. A red run means one did not. An extension is allowed to *add a new gate* (more ways to go red) or *add a new source of evidence and work* (more that has to pass) — it is never allowed to make an already-red run go green by softening, reinterpreting, or skipping a check the plugin owns.

The pocket test:

> **If your change could make a red run green, fork. If it can only make a green run red, extend.**

Concretely, extensions **cannot**: disable a shipped reviewer from inside a knowledge file, rewrite the failure taxonomy, mark a failing lane advisory, mutate canonical pipeline state, or hand a gate a verdict it didn't compute. The two places that *can* subtract — `reviewers.remove` and `commands.<repo>.allowUnverified` — are config keys, so a subtraction is a one-line, reviewable, auditable diff in `.claude/second-shift.config.json`, never a side effect buried in prose. Everything additive is fail-closed: an unresolvable reference is a config-lint failure, not a silent skip.

Hold onto that and the rest of this document is just *which mechanism*.

## 2. Decision guide — which mechanism

You have a repo-, org-, or domain-specific need. Walk it down this list; the first row that fits is your answer.

| You want to… | Use | Layer | Blocking? |
| --- | --- | --- | --- |
| Change a **value** the plugin hardcodes (a path, a command, a label set, the web-component globs) | `commands` / `paths` / `tracker.labels` / `reviewers.webComponentGlobs` config | config | n/a |
| Add a **check of your own** to every run (a linter, a contract check, a custom test suite, a schema-diff gate, a license scan, a codegen-drift check) | `commands.<repo>.extraLanes` (EP-2) | config | yes — the scheduler runs it after every build |
| Add **domain knowledge** a shipped agent should read (blocker mutants, security rules, review context, design tokens, doc routing) | an **extension file** under `.claude/second-shift/` | knowledge | additive to that agent |
| Add a **whole new reviewer** dimension to the ad hoc `/review-toolkit:review-lead` for this repo | a repo-local agent in `.claude/agents/` + `reviewers.add` | config + agent | it's a reviewer; the lane's review does not dispatch it (§3.3) |
| Turn on **design-fidelity** review against Figma or Claude-Design | `design.provider` config | config | yes — per-ticket frames, route smoke, review render |
| Ship any of the above **across many repos in your org**, versioned and pinned | a **companion pack** plugin (EP-5) that the config points at | its own plugin | per the mechanism it uses |

**Three rows used to sit in that table and no longer do.** `stageWorkflows` (EP-6),
`implementDelegates` (EP-7) and `planGates` (EP-8) were dispatched by the ten-stage lane, which
was deleted, and their config keys were retired with it: `config-lint` now rejects each by name. They are not
an answer to anything, which is why they are out of a table whose contract is "the first row that
fits is your answer". Their shape is kept as a **design record** in §3.6–3.8, because whether the
pipeline grows a consumer-pluggable blocking gate is still an open product question and that
argument is worth not re-deriving. If you carry any of the three in a config today, delete
them — see [`migrations/v1-to-v2.md`](migrations/v1-to-v2.md).

Two cuts make almost every decision:

- **Value vs knowledge vs behavior.** If two repos would differ on a *string*, it's config. If they'd differ on *prose* (why/how/gotchas), it's an extension file. If they'd differ on *what runs*, it's an extraLane or a reviewer — both registered from config so the behavior change is auditable. (This is the litmus test from [`context-model.md`](context-model.md), applied.)
- **One repo vs the whole org.** A single repo's knowledge lives in that repo (`.claude/second-shift/`, `.claude/agents/`). Knowledge or agents shared across an org's repos get **packaged once** as a companion pack (§4) instead of vendored N times — the same disease this marketplace cures for the tooling, one layer up.

When two rows both seem to fit, prefer the **narrower, more auditable** one: config over a file, a file over an agent, a repo-local agent over a companion pack. Reach for a companion pack only when the duplication across repos is real.

## 3. Worked examples

One minimal example per extension point. Throughout, `acme` is a stand-in for your org or repo — substitute freely.

### 3.1 Values — reparameterize a shipped literal

A value the plugin would otherwise hardcode lives in config, and every such key defaults to the shipped literal, so set only what differs:

```jsonc
{
  "paths": { "plansDir": "docs/decisions" },                     // where the intake record is committed
  "tracker": { "labels": { "queue": "ready", "claimed": "wip" } }, // your tracker's label vocabulary
  "reviewers": { "webComponentGlobs": ["src/**/*.vue"] }          // a11y + design-fidelity routing of the ad hoc review-lead — the default is repo-wide; set it for another extension or a narrower surface
}
```

Pure parameterization — no ordering, no logic. A published key that nothing actually reads is caught by `check-config-shadowing.sh` (surface rot is a lint failure, not a silent no-op).

The mirror-image rot — a key nothing *sets*, so the shipped default silently matches nothing in your repo — is reported by [`config-grill.sh`](../plugins/second-shift/skills/onboard/tools/config-grill.sh), which `/second-shift:onboard` runs on its draft before the accept-or-edit screen and `/second-shift:doctor` runs on the committed config. `config-lint` cannot see any of it: absence is legal for every optional key, so a structural validator never looks at the tree. The grill does look and names what you get for setting the key; its findings are advisory. Field reference: [`config-schema.md`](config-schema.md).

### 3.2 `extraLanes` — add a verify command

You have a check the built-in lanes don't cover (a custom lint, a contract test, an i18n audit). Add it as an extra lane on the relevant repo:

```jsonc
{
  "commands": {
    "app": {
      "lint": "pnpm lint", "typecheck": "pnpm tsc --noEmit", "test": "pnpm test",
      "extraLanes": [
        {
          "name": "openapi-drift",
          "when": ["src/api/**", "openapi.yaml"],   // changed-file globs; absent = always run
          "commands": ["pnpm openapi:check"],
          "failureClass": "TEST_FAILURE"             // MUST be an existing taxonomy value
        }
      ]
    }
  }
}
```

`/dev-pipeline:run` runs extra lanes itself after every build, **sequentially after** the built-in `lint` / `typecheck` / `test` / `format`, never interleaving or replacing them. A lane with `when` globs runs only when the branch changes a matching file (counted from the intake record's commit); one without runs always. Every lane **blocks**: a red one sends its log to the next build session and spends one attempt on the checks-red counter (`RUN_CHECKS_RED_MAX`, default 3), never a build round. The build session is told to run the same commands before it pushes, so a red is usually caught before the scheduler sees it. `failureClass` must be one of the closed taxonomy values (`FORMAT`, `LINT_AUTOFIX`, `TYPE_ERROR`, `TEST_FAILURE`, `PLAN_CMD_FAILURE`, `INFRA`) — extensions borrow the taxonomy, they never extend it; the scheduler treats every red the same way.

A ticket can add checks of its own too: its intake record's `## Checks` section lists commands the scheduler runs beside the configured ones, for that ticket only.

A build/compile step (`ng build`, `tsc --noEmit --project ...`) is a common `extraLanes` use: it runs after the built-in lanes, and — unlike a lint or unit-test lane — catches breaks a spec doesn't happen to exercise (e.g. an Angular AOT template referencing a nonexistent property, invisible to `typecheck`/`test` unless some spec transitively imports the broken component). `failureClass: "TYPE_ERROR"` fits: the class already covers compile-time breaks the type-check lane didn't catch. `/second-shift:onboard` drafts this automatically when it detects a build command.

### 3.3 `reviewers.add` — a repo-local reviewer

A whole review dimension the shipped panel doesn't cover. Write the agent where agents live, register it in config:

```
.claude/agents/acme-orders-reviewer.md      # ordinary Claude Code agent frontmatter + prompt
```

```jsonc
{
  "reviewers": {
    "add": [
      { "name": "acme-orders-reviewer", "dimensions": ["order-lifecycle", "idempotency"] }
    ]
  }
}
```

The ad hoc `/review-toolkit:review-lead` now dispatches it alongside the shipped reviewers under the same confidence protocol; `dimensions` is a dedup/routing hint. The lane's review does not: it is one session that reviews the diff itself and dispatches only a design-fidelity reviewer, on a record with design frames. To put a domain rule in front of the lane's review, write it into `review-context.md` (§3.4). The ad hoc review dispatches a repo-local reviewer at the `code` tier unless `reviewers.modelOverrides` names it: the `model:` in its own frontmatter is not read. `check-reviewer-references.sh` unions the plugin registry with your `reviewers.add`, so a registered agent with no file (or a file registered nowhere, or one shadowing a shipped reviewer name) fails the lint. Repo-local agents are referenced **bare**; that's how the two roots disambiguate ([`namespaces.md`](namespaces.md) rule 2). To *drop* a shipped reviewer instead (e.g. db-reviewer in a pure-FE repo), that's `reviewers.remove` — a subtraction, hence config, hence one auditable line.

The `review panel` Decision Ledger row is retired. Intake no longer asks for one, and the lane's review gives such a row no special handling.

### 3.4 Extension file — domain knowledge for a shipped agent

The shipped agents are domain-blind by design; you feed them domain knowledge through fixed, documented paths under `.claude/second-shift/`. Missing file = generic behavior, so this is purely additive.

```
.claude/second-shift/security-rules.md      # read by security-reviewer, treated as additive rules
.claude/second-shift/blocker-mutants.md      # extra blocker-class mutants for unit-test review
.claude/second-shift/review-context.md       # repo-wide calibration core + ownership pointers
.claude/second-shift/review-context/<r>.md   # per-reviewer rules (basename = registry reviewer name)
.claude/second-shift/intake-context.md       # the knowledge-source provider intake asks
.claude/second-shift/doc-routing.md          # change-category → doc-path map for doc updates
.claude/second-shift/design-tokens/*.md      # design-system reference for the design-toolkit
.claude/second-shift/qa-context.md           # targets, channels and test data for /review-toolkit:shakedown
```

The lane's review session reads `review-context.md` itself. It dispatches no reviewer agent except a design-fidelity reviewer on a record with design frames, so a file a reviewer agent loads, such as `review-context/<r>.md` or `security-rules.md`, is read when the ad hoc `/review-toolkit:review-lead` or another caller dispatches that agent. Each consuming agent's prompt names its own file and loads it *if present*, treating the contents as additive — they can tighten review, never weaken the generic protocol. What files exist and who reads them is the table in [`extension-points.md`](extension-points.md); this is the "add evidence" half of the axiom in its purest form. Every file you drop here must match the shipped **extension manifest** or your own `.known-extensions` allowlist (§4.3), or `check-extensions.sh` fails closed on it. Doctor runs that lint on every run, so a typo'd `security-rules.md.md` fails `/second-shift:doctor`; the script lives in the second-shift plugin's `skills/doctor/tools/`. The *named sections inside* `review-context.md` (and `review-context/<r>.md`) have their own lint, `check-review-context-sections.sh`, which matches your H2 headings against the shipped section catalog and flags a drifted spelling (`## Maturity calibration` vs `## Maturity stage`) or an empty section body. It also checks `intake-context.md` and `qa-context.md`. Onboard runs it after it writes `review-context.md` or `qa-context.md`, and doctor shows its findings as warnings; otherwise it runs only by hand — see [extension-points.md → Authoring the review-context surface](extension-points.md#authoring-the-review-context-surface).

One class of extension prose is subtractive **in effect** despite the additive surface: maturity-calibration claims ("no auth system exists yet") that reviewers honor as severity downgrades. A stale claim is a standing waiver no diff ever re-reviews — the pocket test failing with nobody having changed anything. Those claims must be declared as **verified calibration claims** (the fenced `second-shift-claims` block — grammar in [`extension-points.md`](extension-points.md)): a mandatory `reverify-by` expiry past which reviewers treat the claim as absent. The mechanism itself honors the axiom — an expired claim stops waiving anything; nothing makes a claim grant more.

### 3.5 `design.provider` — turn on design-fidelity review

An opt-in axis, off unless the key is present:

```jsonc
{ "design": { "provider": "figma" } }        // or "claude-design"
```

`figma` selects the figma-faithful skills and requires a Figma MCP connection; `claude-design` selects the design-faithful skills. Its frames are files committed in the repo (HTML or pictures), or screens that intake saves from a Claude Design. Only the saving needs the claude.ai artifact tools, in the intake session. The build and the review read the files and need no such tools. With a provider set, every ticket's intake record must declare its screens (`## Design frames`) or disarm with a reason, or the run refuses. Absent key = a run behaves exactly like a non-design run. The design-system reference itself (component catalog, token roles) is knowledge — it lives in `.claude/second-shift/design-tokens/*.md`, an extension file per §3.4. To let the scheduler smoke each declared route and the sessions render what they built, add the `design.liveRender` block — see [`live-render.md`](live-render.md).

### 3.6 `stageWorkflows` — a blocking gate owned by you (EP-6) — **RETIRED**

> **Historical record — retired. The config key does not exist.** This extension point
> was dispatched by the staged lane, since deleted; the key was removed from the schema and
> `config-lint` now rejects it by name. The section is kept, in the **past tense**, because the
> shape argument is the legitimate part: whether second-shift keeps consumer-pluggable blocking
> gates and delegate seams at all, and what would dispatch them on the pipeline, is an open
> product decision, and
> this is the record it would start from. Everything below describes a mechanism **as it was
> designed**, not one you can turn on. Nothing here is current behavior.
>
> Keeping the key instead was considered and rejected. A dead-but-legal key **silently disarms**
> what a consumer registered: they upgrade, see no error, and believe their gate still runs. A
> rejection is the only mechanism that reaches them. Re-adding a key later is a minor release;
> removing one is breaking — so the retirement happened in the window that deletion already opened.

The need it answered: something heavier than a verify command — a real workflow that ran at a chosen stage and blocked completion. A schema-compatibility gate before implementation, a codegen-drift check, a license scan. (For that need today, reach for `extraLanes` (§3.2): it is a blocking check the scheduler runs after every build.)

```jsonc
// NOT VALID CONFIG — config-lint rejects this key by name. Shown as designed.
{
  "stageWorkflows": [
    { "stage": 5, "name": "schema-compat", "workflow": "acme-platform:workflows/schema-compat.mjs" },
    { "stage": 6, "name": "license-scan",  "workflow": "tools/license-scan.mjs" }
  ]
}
```

The `workflow` was either `"<plugin>:<relpath>"` (a companion pack's script, §4) or a repo-relative path. As designed, it was dispatched **after** the named stage's built-in sub-steps and **before** that stage's completion write, as a blocking sub-step — no advisory field, because advisory gates don't exist here. The result was recorded under `stageCheckpoint[N].extWorkflows[<name>]`; a failure produced the stage's standard fail-fast write with reason **`ext-workflow-failed`** (your name in the detail field), and the workflow could write state **only** via the staged lane's checkpoint payloads namespaced `ext:` — adding evidence, never reinterpreting what the pipeline had recorded. Two things are still true today: registration lives in *consumer config* (auditable, per-repo) rather than the plugin manifest, and an unresolvable reference is a config-lint failure.

### 3.7 `implementDelegates` — route implementation work to a specialist (EP-7) — **RETIRED**

> **Historical record — retired. The config key does not exist.** This extension point
> was dispatched by the staged lane, since deleted; the key was removed from the schema and
> `config-lint` now rejects it by name. The section is kept, in the **past tense**, because the
> shape argument is the legitimate part: whether second-shift keeps consumer-pluggable blocking
> gates and delegate seams at all, and what would dispatch them on the pipeline, is an open
> product decision, and
> this is the record it would start from. Everything below describes a mechanism **as it was
> designed**, not one you can turn on. Nothing here is current behavior.
>
> Keeping the key instead was considered and rejected. A dead-but-legal key **silently disarms**
> what a consumer registered: they upgrade, see no error, and believe their gate still runs. A
> rejection is the only mechanism that reaches them. Re-adding a key later is a minor release;
> removing one is breaking — so the retirement happened in the window that deletion already opened.

The need it answered: certain implementation work done by a specialist agent instead of the inline implementer — a migrations specialist for schema changes, a codegen agent for a generated surface. (The pipeline is outcome-gated and silent on *how* a diff is produced, so a build session may still dispatch such an agent by choice. What has no home on the lane is the declared, config-routed, pre-flight-validated form.)

```jsonc
// NOT VALID CONFIG — config-lint rejects this key by name. Shown as designed.
{
  "implementDelegates": [
    { "surface": "db/migrations/**", "agent": "acme-platform:migration-writer" },
    { "surface": "unit",             "agent": "acme-unit-author" }
  ]
}
```

`surface` was a path glob or the reserved key `unit`; matching work items routed to the delegate. The delegate's output then passed through the **unchanged** scope-enforcement gate and every downstream gate — it *added work* (a different author) and *waived nothing*. `agent` was `"<plugin>:<agent>"` (a companion pack) or a bare repo-local agent name, and an unresolvable one failed closed at pre-flight. That pre-flight arm went with the key: `check-extensions.sh` had been enforcing referential integrity on behalf of a dispatcher that no longer existed, which could only ever block a run, never protect one.

### 3.8 `planGates` — a blocking plan-review gate (EP-8) — **RETIRED**

> **Historical record — retired. The config key does not exist.** This extension point
> was dispatched by the staged lane, since deleted; the key was removed from the schema and
> `config-lint` now rejects it by name. The section is kept, in the **past tense**, because the
> shape argument is the legitimate part: whether second-shift keeps consumer-pluggable blocking
> gates and delegate seams at all, and what would dispatch them on the pipeline, is an open
> product decision, and
> this is the record it would start from. Everything below describes a mechanism **as it was
> designed**, not one you can turn on. Nothing here is current behavior.
>
> Keeping the key instead was considered and rejected. A dead-but-legal key **silently disarms**
> what a consumer registered: they upgrade, see no error, and believe their gate still runs. A
> rejection is the only mechanism that reaches them. Re-adding a key later is a minor release;
> removing one is breaking — so the retirement happened in the window that deletion already opened.

The need it answered: an extra reviewer of the *plan itself* — a QA-tier review of the test strategy for a surface, an ADR-compliance check — able to block a bad plan before any code was written. The pipeline has no plan gate for one to be additive to; the intake record is judged by the review session, after the diff exists.

```jsonc
// NOT VALID CONFIG — config-lint rejects this key by name. Shown as designed.
{
  "planGates": [
    { "name": "api-plan", "surface": "tests/api/**", "agent": "acme-qa-pack:api-test-plan-reviewer" }
  ]
}
```

As designed, each plan gate ran **after** the built-in plan gates (plan-reviewer, design FE-spec, unit-test-plan) as an additive trinary reviewer over the plan, appearing in the gate ledger as `plan-gate:<name>`; `surface` (optional) scoped it to plans touching that glob, and a `block` mapped to the existing `plan-reviewer-block` reason (no per-extension enum value) — able to make a passing plan review *block*, never to waive a built-in gate. It was conceived as the plan-stage counterpart of `extraLanes` and `reviewers.add`, but that symmetry no longer holds: **those two still run** — `extraLanes` by the `/dev-pipeline:run` scheduler and `reviewers.add` by the ad hoc `review-lead` — while this seam has no dispatcher. `agent` was `"<plugin>:<agent>"` or a bare repo-local name; an unresolvable one failed closed at pre-flight.

### 3.9 Companion pack — package the above for the whole org

When the extension files or reviewers above would be copied across many of your repos, package them once as a companion pack plugin and point config at it. That's §4.

## 4. The companion-pack contract (EP-5)

A **companion pack** is your own private plugin — same distribution mechanics as second-shift, different visibility — that carries the org-wide half of your extension surface: shared domain reviewers and shared knowledge files. (It used to carry shared workflow scripts and delegate agents too — the EP-6/EP-7 targets — but the config keys that referenced them are retired; see §3.6–3.7.) It's the concrete form of the "org/platform overlay" (layer 2) named in [`context-model.md`](context-model.md): author org knowledge once, version it, pin it, instead of vendoring it into every repo.

A consumer repo enables the companion pack alongside second-shift, copies the pack's reviewers into `.claude/agents/` and registers them **bare** in `reviewers.add` (§4.2), and declares its knowledge files in `.known-extensions` (§4.3). The pack itself never edits a consumer's config; wiring is always the consumer's auditable choice.

### 4.1 The two-pin model

A companion pack sits *between* the public second-shift release and your repo's own knowledge, so a consumer pins **two** independent things:

1. **second-shift** — the public marketplace, pinned by marketplace `ref` + per-plugin `version` (the mechanism in [`onboarding.md`](onboarding.md)).
2. **the companion pack** — your private marketplace, pinned the same way, on its own release cadence.

They upgrade independently: bumping your org pack's domain rules is a companion-pack release and a one-line `ref` bump in the consumer, touching neither the public plugins nor unrelated repos. Both pins are the durable kind — marketplace `ref` so the catalog can't drift, plus the plugin `version` the install cache is keyed by.

### 4.2 Namespaced agents and workflows

Inside the plugin system, everything a companion pack exposes is addressed `<pack>:<name>`, exactly like the shipped plugins ([`namespaces.md`](namespaces.md)). Config is the exception for reviewers:

- **Reviewers** reach the review-lead registry only as repo-local agents. `reviewers.add` takes repo-local agents only: `check-reviewer-references.sh` resolves each name to `.claude/agents/<name>.md` in the consumer repo and has no companion-pack root. So the consumer copies the pack's reviewer into `.claude/agents/api-test-reviewer.md` and registers it bare, `"api-test-reviewer"`. A qualified name such as `"acme-platform:api-test-reviewer"` fails that check (`DANGLING` and `QUALIFY`), and the review-toolkit hook runs the check on every `git commit` and denies the commit. The copy is a plain file in the repo's history; refresh it from the pinned pack release when you bump the pack.
- **Workflows** a pack ships use the same `"<pack>:<relpath>"` form in references. The Workflow tool resolves neither a bare filename nor a plugin-cache path, so a caller resolves the pack's install path and stages the script into its session scratchpad before dispatching it (as `review-lead`'s pre-flight does); never hard-code a filesystem path into another plugin. No *config* key points at one any more — the two that did (`stageWorkflows`, `implementDelegates`) are retired.

Bare against qualified is how `check-reviewer-references.sh` tells a repo-local reviewer from a plugin-shipped one ([`namespaces.md`](namespaces.md) rule 2). Its `SHADOW` check refuses a copied file whose name equals a shipped agent's name, so give pack reviewers names the shipped plugins do not use.

### 4.3 Vendoring the pack's knowledge files: `.known-extensions`

Extension *files* a companion pack expects under `.claude/second-shift/` (say an `api-testing/*.md` set the pack's reviewers read) won't match the plugin-shipped extension manifest, so `check-extensions.sh` would fail closed on them. The consumer declares them, additive-only and auditable, in a repo-maintained allowlist:

```
# .claude/second-shift/.known-extensions   (one glob per line)
api-testing/*.md
platform/*.md
```

`check-extensions.sh` (run by `/second-shift:doctor`) unions these globs onto the shipped manifest. A stray or typo'd file still fails that lint, while letting your org's companion/repo-local files live legitimately alongside the shipped set. The allowlist widens what's *recognized*; it never widens what any file is *allowed to do* — extension files remain additive-only no matter where they came from.

---

## 5. End-to-end case study: an API-test QA tier

> **Half of this study is a historical record — read §3.6-3.8 first.** Three of the five
> mechanisms it composes (`stageWorkflows`, `implementDelegates`, `planGates`) lost their
> dispatcher with the staged lane and then their config keys: `config-lint` rejects them by name, so
> a config carrying them **fails config-lint**. The `extraLanes`, `reviewers.add` and
> extension-file halves still run, and the config block below carries only those.
> The retired halves are shown separately, as design record, because this is the only worked
> example of how the five composed — and it is the argument any replacement dispatcher would
> have to satisfy.

The single snippets above each touch one seam. Real capabilities compose several. Here's a worked case a QA-minded org actually wants: **black-box API tests as a first-class pipeline concern** — the plan's API-test strategy gets reviewed *before* code is written, the tests are authored by a specialist, the suite runs as a blocking gate, and the tests themselves get code-reviewed. That's four different gating moments, so it's four seams — packaged once as a companion pack, `acme-qa-pack`, and wired from each consumer's config.

**What the pack ships** (authored once, versioned, pinned — §4):
- `agents/api-test-plan-reviewer.md` — reviews the plan's API-test strategy (trinary verdict).
- `agents/api-test-coder.md` — a write-only agent that authors black-box tests under `tests/api/`.
- `agents/api-test-reviewer.md` — reviews the written test code.
- `skills/api-testing/` — the shared "how we write API tests here" playbook the agents load.

**What each consumer repo copies** (§4.2): the pack's `agents/api-test-reviewer.md` to
`.claude/agents/api-test-reviewer.md`. The other two agents have no config seam today. If you copy
`api-test-plan-reviewer.md` so that a session can dispatch it by choice, tag it
`<!-- review-lead-skip: plan reviewer, not a panel reviewer -->`; otherwise
`check-reviewer-references.sh` reports it `ORPHAN`, because its name ends in `-reviewer` and
`reviewers.add` does not register it.

**What each consumer repo puts in `.claude/second-shift.config.json`** — the two seams of the
tier that still dispatch, registered and auditable. This block is a complete config: paste it
into a repo that has `.claude/agents/api-test-reviewer.md`, and both `config-lint` and
`check-reviewer-references.sh` pass. In your repo, keep your own `tracker` and `commands`
entries and merge in the `extraLanes` entry and the `reviewers` block.

```json
{
  "configVersion": 3,
  "tracker": { "type": "github" },
  "commands": {
    "app": {
      "extraLanes": [
        { "name": "api-tests", "when": ["src/**", "tests/api/**"],
          "commands": ["yarn test:api"], "failureClass": "TEST_FAILURE" }
      ]
    }
  },
  "reviewers": {
    "add": [{ "name": "api-test-reviewer", "dimensions": ["api-testing"] }]
  }
}
```

- **Run the suite** (`extraLanes`) — live: the scheduler runs it after every build as a blocking
  check, only when the branch changes API surface (`when`).
- **Review the tests** (`reviewers.add`) — live in the ad hoc review-lead, which reads it when it
  selects the panel. The written tests get a domain code review there; the lane's one-session
  review does not dispatch it. The name is bare: the reviewer is the copy in `.claude/agents/`.

**And the two seams that are gone.** The block below is **not valid config** — `config-lint`
rejects all three of these keys by name. It is reproduced because the tier's *shape*
argument depends on it: the point of the study is that a QA tier wants a gating moment at the
plan and a different author at the implementation, and neither has a home on the lane today.

```jsonc
// RETIRED — DO NOT PUT THIS IN A CONFIG. Design record only (§3.7-3.8).
{
  // gate the PLAN (§3.8). As designed: block a ticket whose API-test strategy is wrong
  // before any code exists. No equivalent on the lane — the record is judged at review.
  "planGates": [
    { "name": "api-plan", "surface": "tests/api/**", "agent": "acme-qa-pack:api-test-plan-reviewer" }
  ],
  // route the WRITING (§3.7). As designed: route API-test work to the specialist instead of
  // the inline implementer. A lane build session may still dispatch the same agent by
  // choice — what is gone is the declared, config-routed form.
  "implementDelegates": [
    { "surface": "tests/api/**", "agent": "acme-qa-pack:api-test-coder" }
  ]
}
```

Plus the pack's harness reference, declared so the manifest lint recognizes it (§4.3):

```
# .claude/second-shift/.known-extensions
api-testing/*.md
```

**How it maps — one seam per gating stage:**

| Gating moment | Seam | What runs | Fails how | Status |
| --- | --- | --- | --- | --- |
| plan review | `planGates` (EP-8) | `api-test-plan-reviewer` judges the plan's test strategy | `block` → `plan-reviewer-block` | **retired** — no equivalent on the lane |
| implement | `implementDelegates` (EP-7) | `api-test-coder` writes `tests/api/**` | output passes the unchanged scope + downstream gates | **retired** — a session may still choose the agent |
| verify | `extraLanes` (EP-2) | the API suite runs | nonzero → red, checks-red budget | live (`/dev-pipeline:run`) |
| code review | `reviewers.add` | `api-test-reviewer` reviews the tests | its verdict folds into the review-lead report | live in the ad hoc `/review-toolkit:review-lead` only — the lane's review does not dispatch it |

Every one of these **adds** a gate or a unit of work; not one can waive a shipped check — an API-test tier can only make a green run *red* (a bad plan, a failing suite, a rejected review), which is exactly the fork-vs-extend line from §1. And because the wiring lives in the consumer's config, anyone auditing the repo sees the whole tier in one file — while the *implementation* (agents, skill) is versioned and pinned in the pack, bumped independently.

> **Copy, then register bare.** The pack's agents and skill are copied by hand into the repo's `.claude/agents/` and `.claude/skills/` and referenced **bare** — `api-test-reviewer`, not `acme-qa-pack:api-test-reviewer` — so every byte influencing a run is visible in the repo's own history. There is no sync command; the copy step belongs in the pack's install notes. This is the only form `reviewers.add` accepts today. The qualified `acme-qa-pack:…` names appear only in the retired block above, where they were the designed form for keys that no longer exist.

---

**In one breath:** config for values and switches; extension files to add evidence; `extraLanes` to add a blocking check and `reviewers.add` to add a review dimension — both registered from config so they're auditable; a companion pack to ship any of it across an org, two-pinned and namespaced. (The plan-gate and delegate seams that once sat alongside them are retired and survive only as the design record in §3.6-3.8.) And through all of it: extensions add, they never subtract; if your change could turn a red run green, you wanted a fork.
