# Testing

How this repo tests itself, what tier a new test belongs to, and the one tier that
deliberately does not run in CI.

The short version lives in [`CLAUDE.md`](../CLAUDE.md) under **Verification**; this file
carries the reasoning and the operator-run adversarial recipe.

## What survives as a register

[`docs/pipeline-manifesto.md`](pipeline-manifesto.md) names the register rule;
this section is its consequence, not a second copy of it. A number a command could produce in one
call is not committed as a table — it is re-derived when it is needed.

What is committed is what a human, not a command, decided:
`scripts/fail-open-sites.tsv` — each row states something no `find`/`wc`/`git ls-tree` could
re-derive: an adjudicated disposition.

`scripts/fail-open-sites.tsv` is the disposition of every site the `pipeline` leg of
`scripts/check-fail-open-shapes.sh` enumerates (a `| grep -q` whose producer can die and read as
"no match"). The guard's `--list` output is the denominator and the table must cover it exactly:
an unclassified site reds, and so does a row whose anchor no longer resolves or no longer covers a
live site.

## How the sweep runs

One script owns it, locally and in CI:

```bash
SKIP_STRESS=1 bash tools/run-selftests.sh --full
```

It runs every `*-selftest.sh` of the repo, `SELFTEST_JOBS` (default 4) at a time, and prints each
suite's log as one block, in path order. A suite that fails, or that gives no verdict because its
worker died, makes the sweep red and is named at the end. The header of the script has the flags, the
variables and the exit codes. The `*-selftest.mjs` files run through
`plugins/review-toolkit/workflows/workflows-mjs-selftest.sh`.

**Without `--full`** the suites in `tools/slow-suites.txt` are left to CI, and each one is named. A suite
that takes about ten seconds or more goes on that list. The lane runs this form, through this repo's
`commands.test`. `SELFTEST_CHANGED_FROM=origin/main` brings back each slow suite that the branch changed.
`SELFTEST_BASH=/bin/bash` runs the suites under bash 3.2 on a Mac. A slow suite that the branch did not
change stays with CI, also when the script that it tests changed.

**One result line per suite.** After all logs the runner prints
`file<TAB><passed|failed><TAB><path from the repo root>` for each suite with a verdict. `run.sh` reads the
lines and does not run such a suite again from the record's `## Checks`;
[`config-schema.md`](config-schema.md#result-lines-of-a-test-command) has the rule.

**In CI** each pull request and each push to `main` runs the full sweep on ubuntu, in two shards. The job
`lint-and-selftests` carries the check name that the `main` ruleset requires. The shards skip on the
release PR when its diff is `derive-release.sh` output only; `release-base-swept` must then have seen
main's push run green at the commit `release/next` was cut from. The full macOS sweep runs only at night,
in `nightly-guards.yml`, and by hand with `gh workflow run nightly-guards.yml`. So a break that only macOS
shows can be in `main` for a day. A red night comments on the open "nightly macOS sweep red" issue, or
files one. The macOS sweep sets `SKIP_STRESS`, and the ubuntu one does not.

**A killed sweep** leaves the `mktemp` directories of its suites on the disk, and they can turn a later run
red in a suite that your change cannot reach. This finds those of the runner and of the scheduler's
suites; the other suites use other names:

```sh
find "${TMPDIR:-/tmp}" -maxdepth 1 -name 'run-selftest*' -mmin +60 -print
```

Before you remove one, make sure that no other worktree on the machine has a run in flight.

## Why a tier map at all

CI here is **model-free by design** — no API-billed calls. That constraint is what makes the
tiering non-obvious: a repo whose product is AI tooling cannot test its product the way its
product tests other repos. So the tiers below are the model-free equivalents of the classic
pyramid, plus one tier that is honest about being outside CI.

| Classic tier | Here | Status |
| --- | --- | --- |
| Unit | Per-tool behavioral selftests — execute one script against tempdir fixtures, assert exit code / output / state | Established |
| Contract | `check-lockstep-pairs.sh` — `LOCKSTEP` marker groups discovered from the tree and compared; + registry and schema lints (config-lint ↔ schema, model tiers, text-contract carriers) | Established |
| Integration | `plugins/dev-pipeline/skills/run/run*-selftest.sh` — the scheduler driven end to end against a fake `claude` and a fake `gh`, one case per scheduler behavior | Established |
| Runtime | `plugins/review-toolkit/workflows/runtime-shim-selftest.mjs` — executes real Workflow `.mjs` bodies with injected fakes | Established |
| Adversarial | Model-tier audit workflows — **operator-run, never CI** | This document |
| Benchmark | `plugins/review-toolkit/evals/code-review-bench-eval/` — a reviewer scored on a public PR set with known bugs — **operator-run, never CI** | This document |
| Replay | `plugins/review-toolkit/evals/review-replay-eval/` — today's lane review and blind arms replayed on past PRs, graded blind against defects found later — **operator-run, never CI**; its harness runs in CI on a synthetic fixture | Its README |

### The lane's scenario: `run*-selftest.sh`

The lane is one script, `plugins/dev-pipeline/skills/run/run.sh`, and its test story is one scenario,
split into slices (`run-selftest.sh`, `run-queue-selftest.sh`, … `run-verdict-selftest.sh`) only so the
sweep runs them concurrently — as one suite it was most of a CI run's wall clock. Every slice sources
`run-selftest-lib.sh`, which puts a fake `claude` and a fake `gh` on the path (`RUN_CLAUDE`, `RUN_GH`), builds
a fixture per case — a bare origin, a main checkout with a config and an intake record, an empty
worktree root — and drives `run.sh` to a terminal. Each fake session plays one scripted behavior
(`build-pr`, `review-approve`, `review-wrong-sha`, `build-stubborn`, …) from a plan file, so a case
reads as the sequence of sessions it stages. Assertions land on the terminal slug, the exit code,
and what the fakes recorded: labels, the claim marker, the spawn flags, the prompts, the PR body
and its cost block.

The invariants the suite exists for are the three adjudication properties: the checks are run
by the scheduler from the record's first commit, the build's work is collected on exactly one open
PR before any check runs, and a verdict counts only as an unedited comment naming the current head,
posted inside the review session's window by the account the scheduler writes with.

**A change to `run.sh` that a user or a run would notice lands with a case that fails without it.** A new
terminal, refusal or outward write that no case reaches is untested by construction — the suite is the
only place the scheduler runs. Wording and small helper changes need no case. The list of what is noticed is
in [`CLAUDE.md`](../CLAUDE.md#a-change-that-people-notice-lands-with-a-test).

## The rules that matter

**Behavioral over textual.** A check that greps a file proves the file contains characters. A
check that runs the thing proves the thing works. Reach for grep only when execution is
genuinely impossible, and say why in the check itself.

**Never test a copy.** The single most expensive failure in this repo's history was two
selftests that re-declared production's dispatch logic inside themselves and then tested the
re-declaration. They were green for months while production diverged, and while one of the
paths they "covered" could not execute at all. If you find yourself pasting a production
function into a test, stop and use the runtime shim.

**Every new guard ships a red-on-mutation demo.** A guard that has never been observed failing
is indistinguishable from one that cannot fail. Break the thing, watch the guard go red, restore
it.

**Prefer one composed scenario to N component checks.** A path can die with dozens of green
selftests when every one of them checks a component against itself. If a change adds a lane
verdict path, extend the `run*-selftest.sh` slice it sits beside. A slice reads nothing another
slice's cases left behind: each runs in its own process with its own scratch dir.

**Never plant what a tool could produce.** A composed scenario can still be hollow if the values
it composes over are typed in by the harness. A planted receipt means the post → read → record
chain it stands for is never executed by anything, and planting hides its own failures: a plant
the consumer rejects, with the stderr discarded, reads green the whole time. Prefer a fake you
execute over a literal you write; where no production tool owns the call, say so at the assertion
instead of implying the literal proves something.

**Characterization is allowed; silent characterization is not.** Covering a script often means
reaching a branch that is wrong but out of scope to fix. Pinning it is correct — an unpinned
wrong branch is free to get quietly worse. But a case asserting broken behavior reads exactly
like a case blessing it, so it must say, at the assertion: what the real behavior is, what the
documented or intended behavior was, why it was not fixed here, and that the case is expected
to flip when it is. A characterization case that only asserts an exit code is indistinguishable
from an author who did not notice.

**Green here is not green where it ships.** A shipped suite lives in this checkout while it is
written and in a marketplace install cache everywhere it is *used*, and the two differ in ways a
suite can silently depend on: there is no git repository above the install cache, and sibling
plugins sit behind a version segment (`<root>/<plugin>/<version>/…`) instead of adjacent under
`plugins/`. Suites have depended on exactly those and been green here the whole time — one
borrowed the repo's git toplevel for its fixtures, so from an install its assertions were skipped
wholesale, and another walked a fixed `../../../../<plugin>` path. So: **a fixture owns its own
repo** (`git init` inside a `mktemp -d`), and **a cross-plugin path goes through a resolution
ladder**, never a fixed hop count — `resolve_sibling_plugin_root()` in
`plugins/review-toolkit/scripts/check-model-tiers.sh` is the reference. Put a case for such a path in
the suite that owns the code. Stage the sibling at a version that is **not** the caller's, so the
same-version rung misses and the cache-walk rung, the one an install uses, has to decide.

**A consumer's configured check runs in a scrubbed child env.** `run.sh` runs every configured
check (`lanes`, `lint`, `typecheck`, `test`, `format`, `extraLanes`, and the record's `## Checks`)
as a `bash -c` child in the worktree, through `env -u` of every name in its `SEAM_SCRUB` denylist.
When this repo dogfoods itself, that child IS second-shift tooling — the configured `test` command
is the selftest sweep — so it must not see the scheduler's own `SECOND_SHIFT_CONFIG` /
`SECOND_SHIFT_REPO_ROOT` / etc.: an ambient value silently re-roots the child, producing spurious
failures unrelated to the code under review.

This is a different concern from the `unset SECOND_SHIFT_CONFIG …` lines at the top of several
*direct-invocation* selftests: those defend against a seam var poisoning the selftest's OWN process
when a sweep or CI's glob runs it directly — a path the check scrub never touches — so both
defenses stay, in depth.

## Dead surfaces: a caller and a reader

A selftest keeps a script covered, not called. `scripts/check-dispatchers-and-readers.sh` is the
mechanized half: every shipped agent has a dispatcher and every schema config key a reader. Two
surfaces it cannot trace by grep stay a checklist for a dead-code sweep:

- **Workflow `args`.** For each `args.<name>` an `.mjs` reads, find a caller that passes it — a
  skill's Workflow call or `run.sh` — and for each argument a caller passes, find the read. One
  without the other is dead.
- **Shell flags.** For each flag a script's option parser accepts, find a caller outside its own
  selftest that passes it. A flag only its selftest passes, or a refusal arm only its selftest
  reaches, is dead.

## Lockstep blocks: discovered, never declared twice

`scripts/check-lockstep-pairs.sh` enforces contracts that exist in two or more copies by
necessity — an agent whose independence contract forbids reading pipeline docs keeps an inline
copy of a rule; Workflow scripts each declare the same schema because the runtime gives them
no import; a template file ships a near-twin of this repo's own workflow. Prose at those sites says
"keep verbatim", and without this guard nothing checks it. It is the replacement for the
prose-presence class: byte-parity beats token presence.

**The markers are the whole declaration.** The checker walks the tree, groups every
`LOCKSTEP-BEGIN <anchor>` site by its anchor, and compares all members of the group. There is no
manifest: a manifest declares every pair a second time and becomes the file every concurrent PR
conflicts on.

**A group of size 1 is a failure.** That is the property a central register could not have. It
catches a marker whose counterpart never existed or was deleted — a block that reads as held to a
copy and is not.

### Writing a marker

    <indent> [# | // | <!--] LOCKSTEP-BEGIN <anchor> [<relation>] [-->]
    <indent> [# | // | <!--] LOCKSTEP-END   <anchor>              [-->]

The marker must occupy its whole line. That rule is load-bearing, not tidiness: a marker NAME
appears in ordinary prose and ordinary code — a doc sentence citing an anchor, a selftest passing
the token to `sed` — and a substring search would enrol those as sites, adding phantom members that
red a correct tree. A line that begins with the token but does not satisfy the grammar fails as
MALFORMED rather than being skipped, because the alternative is a site that silently vanishes.

The optional third token on a BEGIN states the relation, at the site, where the person editing the
block reads it. Omitted means `verbatim` — every member equal after collapsing whitespace runs.
`superset` and `subset` spell the narrowing relation and its direction: the subset's first
single-quoted `'...|...'` literal must be a subset of the superset's. A group whose members
disagree fails; so does an unrecognized token, rather than degrading to the default.

Rationale for a coupling lives at its anchor site. Because `verbatim` compares the whole block,
that prose goes immediately ABOVE the BEGIN marker, never between the markers.

### Inside one plugin: share the text, do not copy it

A `LOCKSTEP` group is for copies that no file can replace. Two users inside one plugin always ship
together, so they read one text, as long as neither of them has to choose to load it:

- **A script that writes a prompt** reads the text out of the skill that holds it. `run.sh` does
  this with `shared_text <skill file> <name>`. The block stands in the skill between a line
  `<!-- SHARED-BEGIN <name> -->` and a line `<!-- SHARED-END <name> -->`. The function prints what
  is between them, without the markers and without their indentation. A block that another plugin
  also has keeps its `LOCKSTEP` markers, and `shared_text` reads those too. `run.sh` reads every
  block before it claims a ticket. A block that is missing, empty, not closed or there twice ends
  the run as `env-shared-text`.
- **Two agents** name one skill in their `skills:` line. Claude Code puts the whole skill into the
  agent's context at its start, and skips a skill it cannot load with no error, so
  `scripts/check-frontmatter.sh` checks each name.

These groups have both copies inside one plugin and stay copies:

- `plan-decision-ledger`, `plan-table-columns` and `plan-table-rule`, between the skills
  `design-faithful` and `figma-faithful`. Claude Code has no preload for a skill in the main
  session. A sentence that says to load another file leaves the choice to the session. A command
  in the skill text can be lost: a setting turns it off, and a refused permission stops the skill.
- `receipt-versions`, between `interviewing-baseline` and `ledger-lint.sh`. Code that reads the
  table out of the skill is about as long as the table, and the lint that runs before each claim
  would depend on the layout of a document.
- `exact-package-manager-pin`, between `detect.sh` and `config-grill.sh`. It is one line of shell. A
  shared file adds more lines than it saves, and a new way to fail.

`jvm-call-pattern` has its copies in two plugins: `doctor.sh` in second-shift and
`pre-commit-typecheck.sh` in dev-pipeline. Two plugins cannot load each other's files safely, because
each one is installed and updated on its own. `config-grill.sh` keeps its own `jq` form of the
Maven and Gradle pattern, outside the pair.

### Two things to know before you edit

- **Deleting BOTH markers of a live pair silently drops it.** Discovery has nothing left to notice.
  It is a visible diff, and the blocks stay covered by their own behavioral suites, but the loss is
  real — the price of having no manifest.
- **A whole-line marker inside a selftest heredoc is a real site.** Fixture trees under `mktemp`
  are outside the walk, but the selftest's own source is not. Build such a line at runtime from a
  variable — `check-lockstep-pairs-selftest.sh` does, and carries a live-corpus case that would
  catch a future paste.

`docs/plans/**` is excluded from the walk, stated as data in the script with its reason: plan
documents quote locksteped blocks verbatim as evidence for a decision, are never edited afterwards,
and are SUPPOSED to drift from the block they quote.

### When the second copy is not prose: derive it

A `LOCKSTEP` group holds two copies of one contract identical. It has nothing to say when the two
sides are not both prose — when a document states a fact **about the code**, and the code is the
only place that fact is true. No marker can catch that sentence going stale: there is no second
copy to compare against.

The shape that fits is a script that **derives** the set from the code — walks the call sites —
and requires the doc's marker-delimited rows to name exactly that set, in both directions. It is
not a prose-presence guard: it fails for a fact that lives in another file. Two properties make
it safe:

- **The doc's rows ARE the claim, not a restatement beside it.** The surrounding prose stops
  enumerating entirely. A machine-readable line that merely accompanies a prose list gives you two
  declarations to keep in sync and guards only one of them.
- **It fails closed on a shape it cannot model.** A derivation that silently returns a smaller set
  when it meets an unfamiliar dispatch reads as agreement. So a call site it cannot place reds
  naming the line — "teach this script the new shape", not "the doc is wrong".

Reach for this when a document asserts something enumerable about shipped code. Reach for a
`LOCKSTEP` marker when the two sides are copies of each other. When neither fits, the coupling is
unanchorable: leave it unmechanized rather than build a guard that cannot fail.

### Couplings considered and declined

Each is a real duplication someone reasoned about and chose not to mechanize, with the reason and
— in most cases — the behavioral guard that carries it instead. A coupling recorded as declined is
a decision that stays visible; one merely omitted is a decision that gets re-litigated. A change
does not owe this list a new entry.

- **`args.config` subset** — the `config:` groups `review-lead`'s dispatch block passes ↔ the
  `config.` reads inside `code-review.mjs`. It has failed in every direction: passing the whole
  parsed config killed a dispatch outright, a `{ reviewers: {} }` recovery serialized cleanly
  while silently disabling every model override, and a dispatch that passed no `config` at all
  ignored the overrides and the tracker type. The caller side is prose around an args object; the
  callee side is an expression whose shape varies per key, so no shared literal fits.
  **Behaviorally guarded**: `runtime-shim-selftest.mjs` Case H takes the group names from the
  dispatch block, picks those groups out of a whole consumer config and executes the real
  `code-review.mjs` body on them — a `modelOverrides` value must reach the dispatched model and
  `tracker.type` must word the scope-completeness fetch. The tier ALPHABET is a different
  coupling and IS anchorable — that one is a live `tier-alphabet-parse` group.
- **The dark-reviewer re-dispatch mandate, across two prose sites.** `review-lead` Step 4b
  mandates one in-session re-dispatch before a `[Coverage gap]` may be recorded, and Step 4b-void
  case 2 reads "still dark after that re-dispatch" as its post-dispatch trigger on an armed spec.
  Loosen the mandate and the void trigger stops matching what Step 4b can produce.
  **Declined, with no guard added.** The only mechanization available is a grep for prose that
  must be present, which the `writing-tests` skill forbids; a `LOCKSTEP` anchor needs
  byte-identical blocks, and these two deliberately are not — a mandate and a void trigger.
  **Reviewer-guarded**: the sites are short, both sit in adjacent sections of one file, and the
  behavior is a session's judgment no selftest executes. The mechanized half —
  the turn-numbered deadline the re-dispatch prompt cites — is held by `check-emit-deadline.sh`,
  where the number actually lives.
- **Test-tier map** (the `writing-tests` skill's "Where a new test goes" ↔ this document's "Why a
  tier map at all"). Two representations of one routing contract, deliberately NOT parallel: one
  is a router keyed by what you are guarding, the other a status table keyed by the classic
  pyramid tier. Forcing a shared literal would collapse a router and a status board into one table
  serving neither reader. Reviewer-guarded: both are short, and a new tier lands with its own
  suite in the same PR.
- **The claimed label's release rationale** — why the label is released by a workflow on close
  rather than by a session — stated in `.github/workflows/unclaim-on-close.yml`, both shipped
  `templates/consumer/second-shift-unclaim.{sh,yml}` headers, `onboard/SKILL.md`,
  `schema/second-shift.config.schema.json`'s `claimed` description and `docs/onboarding.md`.
  These are arguments addressed to different readers — a maintainer's workflow rationale,
  consumer-shipped script headers, a line spoken during onboarding, a schema description surfacing
  in editor tooling — and one shared sentence would flatten prose that is deliberately distinct.
  Nor is it the derive-it shape: what the sites state is a design rationale, not a set the code
  enumerates. The workflow blocks that must not drift between host and template ARE locksteped
  (`unclaim-workflow-*`); the prose is reviewer-guarded.
- **`config-grill.sh`'s restated RUNTIME-resolved defaults** ↔ the readers that resolve them.
  Quoting the SCHEMA default would be a lie the consumer cannot act on: nothing injects schema
  defaults into a config, so the value in force is the reader's fallback. A literal restated at
  several scattered sites cannot be expressed as one canonical against the rest, and they sit
  inside prose sentences and a jq expression where no marker block fits. Guarded by
  `config-grill-selftest.sh`, which asserts each default fires a zero-match finding on a fixture
  tree containing no matching path, so the literal is exercised rather than merely present.
  Revisit if the fallbacks are hoisted into one shared resolver.
- **intake-receipt vocabulary** (Kind enum, open-region and surface disposition enums, the explicit
  empty forms, and a `codebase-derived` row's two evidence forms — ``run: `<command>` → <output>``
  and `cited (<reason>): <path:line>` — with the closed `cited` reason enum `convention | adr`). `interviewing-baseline/SKILL.md` states it in prose and tables; `ledger-lint.sh`
  holds the machine copy. A Kind value added to the doc and not the lint is a value the lint
  rejects with a message naming the enum the author just read. The doc side is a markdown table of
  prose descriptions, not a quoted literal. Guarded by `ledger-lint-selftest.sh`. **The SKILL layer
  is a caller class of its own:** `intake/receipt.md` — the Receipt stage of `/intake`, the one
  receipt writer — prescribes the receipt shape and then runs `ledger-lint.sh --receipt` on it, and
  `intake/explore.md` prescribes the fan-out's skipped and failed lines. Neither is an automated
  caller, so no CI lane reds when the lint tightens past what they describe — the lint simply
  becomes unpassable at agent runtime, where nobody is watching. A change that adds or tightens a
  mandated section MUST move both, and the check is empirical: build a receipt verbatim to the
  prose and lint it.
- **`onboard/SKILL.md`'s benefit clauses** ↔ the docs that own the worked examples. Real — a
  capability whose behavior changes leaves a clause promising something the tool no longer does,
  and onboard is precisely where a human decides on that promise. No literal on either side: the
  clause is a summary IN a sentence, the authority a multi-paragraph worked example. What holds it
  instead: the clause is a POINTER plus one sentence, deliberately short enough that the
  authoritative text stays in exactly one place.
- **Cross-plugin sibling resolution.** `resolve_sibling_plugin_root` is implemented per caller,
  because the hop constants ARE the contract and legitimately differ with each caller's depth under
  its plugin root. `check-emit-deadline.sh` shares a directory with `check-model-tiers.sh` but walks
  an unbounded set of plugin names and unions both layout shapes rather than taking the first that
  hits — pinning it would mean carrying a dead copy purely to be compared.
  `check-emit-deadline-selftest.sh` drives the real script from staged monorepo and cache shapes.

**What does NOT belong in a lockstep group**: a pair already mechanically enforced elsewhere —
model tiers (`check-model-tiers.sh`), the reviewer registry, the section catalog, the text-contract
carriers, config-lint ↔ schema (the `modelOverrides` tier enum is driven from both sides in
`config-lint-selftest.sh`: every schema-declared tier must be accepted, and config-lint's rejection
message must name exactly the schema's enum). Duplicate machinery is worse than none.

## The runtime shim

Workflow `.mjs` scripts are not node-importable: they carry a top-level `return` and reference
runtime-injected globals. That made them look untestable, and the repo settled for token greps.

They are testable. Strip the meta block and wrap the rest:

```js
(async (agent, parallel, pipeline, args, log, phase, budget, workflow) => { …body… })
```

The top-level `return` becomes a legal return from the arrow, and every injected global arrives
as a parameter the test controls. Drive it with a behavior queue of canned agent outputs and
assert on what the workflow actually returns.

The mechanics live in `plugins/review-toolkit/workflows/runtime-shim-lib.mjs` — import them.
`runtime-shim-selftest.mjs` consumes it for per-workflow dispatch-ladder cases.

Notes from building it:

- Model the runtime faithfully. A schema-free dispatch resolves to **text** the workflow parses
  itself; a schema-carrying dispatch resolves to an already-validated **object**. Getting this
  backwards makes cases fail for the wrong reason.
- The meta-strip is a balanced-brace scan, not a parser. That is safe only because
  `runtime-shim-selftest.mjs` Case R lints every workflow for meta-literal purity — and "every" is
  every `.mjs` in the plugin's `workflows/` directory. A workflow outside that directory is
  unlinted, which makes the meta-strip unsound for exactly the files it is used on; adding a
  second workflows directory means widening Case R first.
- `workflow` is **last** in the parameter list, and adding a global must stay an append —
  inserting one shifts every existing positional call site, and cases then fail for reasons that
  look like production bugs. No shipped workflow invokes it; the parameter mirrors the runtime's
  injection set, and a workflow that never calls it is driven by omitting the argument.
- A script that drives a workflow must `process.exit()` explicitly. The dispatch ceiling timers
  keep node's event loop alive, so merely reaching the end of the file hangs for fifteen minutes
  rather than returning.

## Opportunistic oracles: a SKIP reports nothing

A golden is a claim about *another program's* output, so it wants a case that re-derives it from
that program when it is installed. Two rules:

**Feed the oracle the oracle's input grammar, not the producer's.** If the producer's contract
omits something the oracle's grammar requires — a markdown table's delimiter row, say — handing
the oracle the producer's input makes it read something else, rewrite nothing, and compare
unformatted input against the golden: a case that cannot pass, and that passes review only because
it never runs. Convert the input first.

**Probe a skip-guarded case by supplying the resource.** A case that reports SKIP is asserting
nothing, and neither CI nor a local sweep will tell you which — a lane without the binary skips
forever. Put a real binary on `PATH` and run the suite before believing it. The same move applies
to any fixture whose guard is "when X resolves".

## Adversarial tier (operator-run, never CI)

The model tier cannot live in CI without API-billed calls. It runs on demand, by an operator, in
a session.

**When to run it:** before a release train, after a large refactor of the lane or its guards, or
when the suite "feels" green in a way nobody trusts. Not on a schedule — it is expensive, and a
schedule turns it into noise.

**The recipe:**

1. **Classify every check in every suite.** One agent per file, fanned out. Each check gets a
   class: behavioral, fixture-tautology, prose-presence, mirror, other. Force a per-file verdict
   of KEEP / TRIM / MERGE / DELETE with reasoning.
2. **Require mutant predictions.** For each file, the agent proposes concrete mutations to the
   guarded code and predicts whether the suite catches them. Predictions that say "survives" are
   the actionable output — they are gaps, stated in advance.
3. **Send an independent skeptic after every prune candidate.** A separate agent, with no access
   to the auditor's reasoning, tries to **refute** the prune: find one realistic regression that
   only the doomed check catches. This is the load-bearing step. In the first audit the skeptics
   upheld 10 prunes and **refuted 2** — and both refutations were correct, catching coverage the
   auditor had misclassified as redundant.
4. **Treat skeptic conditions as binding.** A skeptic that says "safe *only if* X is retained"
   has written a requirement, not a footnote.
5. **Land the evidence with the work.** Audit reasoning and skeptic verdicts belong in the PR
   body, so the next reader can tell a considered deletion from a careless one.

**What it is not.** Not a gate, not a CI job, not a substitute for the deterministic tiers. It is
a periodic audit whose output is *prunes and hand fixes*, executed by the tiers above.

**Cost is real.** The first audit ran ~40 agents over ~2.6M tokens. Budget for it deliberately.

## Benchmark tier (operator-run, never CI)

`plugins/review-toolkit/evals/code-review-bench-eval/` scores a reviewer the way the field is
scored: a vendored set of 50 public PRs from the Martian Code Review Bench, each with a list of
known bugs; the reviewer reviews a blind, offline checkout; a judge on the other model family
matches its comments to the known bugs with the benchmark's own rule; the result is
precision/recall/F1 per arm, appended to the eval's `changelog.md`.

Two rules make the rows comparable over time. **Two sets:** the 10 `dev` PRs are for tuning and
for the rows that a model default change needs; the 40 `heldout` PRs are for a claim, and no prompt
is tuned on them. **A calibration gate:** before any arm is reported, the judge re-scores one
published tool's comments and must agree with that tool's published verdicts on at least 90% of the
known bugs, so a judge drift never reads as a reviewer change.

[`releasing.md`](releasing.md#things-the-derivation-does-not-decide) says when a run is needed: before
the review model default or the tier table moves. A change to review-lead, a reviewer prompt or the
lead-pass checklist ships as built, without a run. The operator starts a replay
(`plugins/review-toolkit/evals/review-replay-eval/`) for a new model or a batch of changes.
`README.md` in the bench directory has the quota arithmetic: a full 10-PR arm is about
45 session-minutes on the seat the checkouts' remote resolves to.
