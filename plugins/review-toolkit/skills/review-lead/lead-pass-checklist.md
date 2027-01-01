# Lead-pass checklist

The calibration content for the review dimensions `review-lead` reviews **in-session** rather than
dispatching: performance, maintainability, complexity, test coverage, and — on the rounds its
conditional did not fire — security. Performance has one exception: when `performance-reviewer` is
dispatched, as the measure trigger in the SKILL's Reviewer Routing does, that seat owns the
dimension. Read this before the pass; apply it dimension by dimension.

It is folded from the five agent contracts of the same names, which still ship and are still
dispatchable. Where a rule below is thinner than you need, the agent file is the long form.

## How to run the pass

**One read of the diff, then per-dimension sections.** Read the diff without the plan files (the
command is in the SKILL's "Before the pass: the plan files stay closed") once, end to end, and hold
it. Then walk the dimensions below in order, against that one read. Do not
re-read the diff per dimension; do not review a dimension by skimming for its keywords.

**Out-of-diff reads only against a named risk.** Open an unchanged file when a specific finding
you are forming has to cite it — the schema behind a claimed missing index, the sibling that
establishes the pattern you are about to call a deviation, the test file you are about to call
absent. Do not open files to prove a negative across the diff: that is what exhausts the pass, and
a fast honest "nothing here in this dimension" is a complete review of it. The depth per change
size is in the SKILL's Review Depth Routing table.

A named risk **always includes** a persisted field the diff newly depends on (see Data provenance
below), and a write a Duplicate delivery trigger reaches (see Duplicate delivery below). Opening the
field's schema — or the write's schema and the handler that delivers to it — is not proving a
negative; it is the minimum read that grounds the claim that the feature works.

It also **always includes** a queue-payload or persisted field the diff renames, removes or retypes
(see Items in flight below). Open its unchanged readers, including a tolerant reader outside the
hunk: whether one accepts the base shape decides whether there is a finding at all.

At every change size, it also **always includes** the search for the closest existing one of a new
thing, and the comments of a file the diff touches (see The closest existing one and Comments the
diff makes false below).

Once the pass is done and the record is read, it also **always includes** a cost, load or
performance risk the decision record names — a `D-n` row or an `OR-n` Open Region recording a
deferred, unmeasured or inherited cost (see "A record-named cost risk" under Performance). Trace
the new entry point that reaches it through the unchanged code that does the work, as far as the
worst-case bound needs: the operator wrote the concern down, so checking it is not proving a
negative.

**Findings out are ordinary findings.** They go into Synthesis Step 1 with the subagents' and are
deduplicated, confidence-filtered and triaged identically. Being found in-session buys a finding
nothing.

## Is the change critical?

Decide this from the diff before the plain review starts (the SKILL's "The outsider session").

<!-- LOCKSTEP-BEGIN outsider-definition -->
An outsider is anyone who lacks the privilege that an action needs: a caller with no login, another tenant or organization, a logged-in user with a lower role, or whoever controls code from outside the repo that runs on a developer's machine or in CI. A change can alter what an outsider can do in seven ways:
- reach: code becomes callable without the needed privilege, such as a public route, a removed guard, a webhook or a callback.
- identity: it creates, checks or changes a token, secret, session, signature, permission or tenant scope.
- data out: it changes what a route returns to an outsider, or what an outsider can enumerate.
- effects: an outsider can trigger something outside the request, such as an email, an invite, a payment or a write to another system.
- cost: an outsider controls how much work the service does, such as an unbounded query, a list size, an upload or a fan-out of external calls.
- interpreted input: an outsider's input reaches a query, a template, a file path, a fetched URL or rendered HTML.
- running code: code from outside the repo, or a stranger's pull request, gets to run on a developer's machine or in CI, such as through a new package, an install script, an agent setting, a hook, an MCP server, an editor task or a CI workflow. A new version of a present package is no match.
<!-- LOCKSTEP-END outsider-definition -->

A change that matches one of the seven ways is critical. A change that only adds or corrects a
protection, and gives an outsider nothing, is not critical. A change that only adds code with a fixed
version (the SKILL's "The outsider session") is not critical for that reason. That session still runs
on it. `critical` is a level of the PR. It is not the severity of a finding.

## Universal rules (every dimension)

### Confidence, and what stays visible

Score every finding 0-100 — 90-100 certain, 80-89 high, 60-79 moderate, below 60 speculative.
**Report only ≥ 80.** A finding scored below 80 is not listed, and neither is a `[Pre-existing]`
one: the report lists only what this PR must address. An old hole goes on the Notes line of its cause instead
("The outsider exception"). The confidence score is for your triage; the report carries no number.

A pass with no finding is a strong review, not a weak one. Do not manufacture a finding to prove
the pass happened.

### New vs pre-existing

For each finding, decide which it is before you decide its severity:

1. Does the same pattern exist in unchanged files — siblings in the same directory or module?
2. If the diff follows an existing imperfect pattern, label it `[Pre-existing]`. It informs
   triage; it never blocks. "The outsider exception" below wins over this rule.
3. If the diff introduces a pattern that exists nowhere else, it is **new**.
4. If the defect lives in unchanged code but **the diff is the first code to depend on it** — it
   newly reads, sends or relies on the defective behavior — the finding is **new**: the diff
   introduces the failure even though it did not introduce the defect. Cite both the diff line
   that depends on it (its anchor for the Pre-Emit Gate) and the out-of-diff line that is
   defective. Sibling consistency does not make it pre-existing: a pattern nobody depended on is
   not an established pattern. It then goes through the two-condition Critical trigger below at
   its own severity — Critical when the defect is confirmed in the defining artifact and it breaks
   the feature's critical path today. The one carve-out is a Duplicate delivery finding (below),
   whose severity its own rule sets.
5. **Cost: new callers or new capacity on an expensive path are new.** When the expensive work
   lives in unchanged code and the diff adds an entry point that reaches it — new callers (a
   machine client, one call per line item), or the same work moved onto other or shared capacity
   — the cost finding is **new**, not `[Pre-existing]`, even when an older route already calls the
   same code. "The old route does the same" does not close it: the exposure is the diff's. Cite
   the diff's entry point (its anchor) and the unchanged line that does the work. Severity comes
   from "Amplification through a new entry point" under Performance. This rule is scoped to
   cost; it does not reach correctness defects, which rule 4 governs.

**A change that follows existing codebase patterns is CONSISTENT, not broken.** The outsider exception
is the one exception.

### The outsider exception

An existing pattern is no precedent for a finding that names what an outsider gains: who can call the
path, and what they get, trigger or make the service spend. For code that runs on a developer's machine
or in CI, it names who controls the code and what it can reach.

- **The diff copies the insecure code, makes it worse or relies on it for protection.** The finding is
  **new** and a `[blocker]`, also when every sibling does the same. Anchor it on the diff line that
  does so.
- **The diff only touches the insecure code, or the code is only nearby.** It is an old hole, never a
  finding, and it does not change the verdict. It goes on an `- old leak:` line in `## Notes` that says
  to file it. Old holes that one change would close share one line (the SKILL's "The outsider session").
- **A maturity note**, such as "no login yet", excuses no such finding. It still lowers every other
  finding.

A finding that names no outsider's gain keeps every other rule of this file.

### The closest existing one

For each new prop, component, exported name and layout in the diff, find the closest existing one in
the repo and compare the two. Local variables are out of scope. When the new surface replaces,
extends or is extracted from another surface, that surface is the neighbor, always. For a layout,
compare the code of the two screens.

- A mismatch is a finding only when it cites the neighbor at `path:line`. For a name, it also cites
  a search that shows the form that prevails in the repo, such as how the other booleans are named.
- A value that a compared design frame sets is not a mismatch. A frame that was not compared sets no
  value.
- One cause is one finding. A match is not reported.

### Comments the diff makes false

For each comment in a touched file that describes behavior the diff changes, unchanged comments
included, check that it is still true. A false one is a finding that quotes the comment and cites
the diff line that made it false. A comment that was already false before the diff is
`[Pre-existing]`.

A finding under this rule or under "The closest existing one" is a **Warning** at most. A repo's own
review rule that makes it Critical keeps its severity. An instance with a wrong result or a failure
today is reported as a correctness finding, at its own severity.

### A recorded decision is not an excuse

In every dimension, a decision in the PR's own ticket, record or plan does not excuse a finding about
a name, a structure, a layout or a comment, whoever made the decision. Raise the finding as if the
decision were absent, and quote the words of the decision in it, never its id.

This rule does not reopen:

- a behavior that the ticket or an operator's answer chose;
- a value that a compared design frame sets;
- the name of an external surface that the ticket states.

### Duplicate delivery

Rule 4's shape, for writes: the diff adds a **new delivery source or a new concurrent writer**
around a write the store does not deduplicate, and an at-most-once, uniqueness or balance invariant
that only an app-level check-then-write enforces becomes load-bearing.

**Trigger.** The diff adds or raises any of these around a write on an existing entity:

- a retry wrapper, or an attempts / delivery-semantics change;
- a new event or webhook handler that writes;
- a second consumer registration, or a new enqueue or schedule site for an existing handler;
- raised worker concurrency;

and the invariant the write threatens has no store-level enforcement in the cited schema. Also a
**new write inside a handler that is already redelivered** — an existing webhook, event or job
handler on at-least-once delivery. There the defective write is in the diff (rule 3, not rule 4),
and it gets the same treatment. Match the triggers in the repo's own registration, enqueue and
schedule vocabulary from review-context's `## Async processing`; a generic keyword match misses
them.

**First, name the write pattern and the invariant.** Name the write's pattern — delete-then-insert,
conditional upsert, overwrite-in-place, insert-new-row (pipeline-reviewer's "Idempotency under
retry" list) — and the at-most-once, uniqueness or balance invariant a replay or a concurrent run
breaks. A write with no invariant to name, such as an overwrite by primary key, is cleared by naming
that pattern to yourself before you move on; it is not listed.

**What clears it.** A replay is a no-op only when it is deduplicated **where the write commits**:

1. the callee enforces an idempotency key the call sends;
2. a unique constraint, or a processed-ID table written in the same transaction;
3. a conditional write or upsert keyed on the job or event id;
4. a Kafka produce inside the same exactly-once transaction.

Producer- or broker-side dedup (a broker job id, a FIFO dedup id, an outbox) does not clear it: it
stops a second enqueue, not a second delivery. Cite the commit-point dedup to clear the finding.

**Grounding.** When `## Async processing` declares at-least-once delivery or automatic retries, the
finding is "a concrete protection the diff fails to apply" (Pre-Emit Gate 2). When no delivery model
is declared, the output is `unable to verify — pointer needed: delivery model` (Grounding below),
not a finding.

**Severity.** The finding is new — rule 4, or rule 3 for the already-redelivered arm — and sibling
handlers that lack commit-point dedup do not demote it (Pre-Emit Gate 3). It is a **Warning** by
default, even on the feature's critical path: this carves it out of rule 4's last sentence. It is
**Critical** only when the duplicated effect is:

- **cross-tenant** — it lands on a record or counter scoped to a tenant other than the one the
  delivery belongs to, or on one shared across tenants; or
- **money or quota** — a charge, refund, payout, credit, balance, or a usage or quota counter.

**A callee in another repo.** When the only possible escape is the callee's idempotency key and its
contract lives in another repo, the finding keeps its severity — a money retry stays Critical — and
carries `unable to verify — pointer needed: <callee idempotency contract>` as the way to clear it.

**The finding names** the trigger line in the diff (its anchor), the write and its schema line, the
pattern and invariant, the delivery model and the `## Async processing` line that declares it, and
the escape that would clear it. It is an ordinary finding; there is no report section for it.

### The two-condition Critical trigger

A finding is Critical only when **both** hold:

1. The diff **introduces** it — a new risk, regression, or rule violation, not an inherited one; and
2. It **would be worse if shipped as-is today** — a concrete failure, exploit, or breach you can
   describe, not a shape that becomes a problem under a hypothetical future change.

One condition without the other is a Warning at most. "The PR makes an existing weakness slightly
more visible" is neither.

**One exception: a missing test.** The three Critical items under Test coverage have no failure
today, so condition 2 does not apply to them. Condition 1 holds when the diff adds or changes the
code that the item names, and a test that the item asks for is missing. Then the finding is Critical.

**A new entry point onto an inherited expensive path meets condition 1.** The cost is inherited;
the exposure is not (New vs pre-existing, rule 5). Condition 2 holds when a caller that ships
today can send the worst request the validation admits. Without one, the finding is a Warning,
which the reviewer may still hold the merge for.

### Pre-Emit Gate

Before emitting any Critical or Warning, answer three questions to yourself. A finding that fails
**any one** of them is dropped or demoted to Suppressed:

1. **Anchored?** Does it cite a specific file path AND a line, symbol, or snippet **from the
   diff** — not from imagined or hypothetical future code? For a rule-4 finding (New vs
   pre-existing), the anchor is the diff line that depends on the cited out-of-diff defect.
2. **Concrete today?** Can you describe a concrete failure that happens, or a concrete protection
   the diff removes or fails to apply, **as the code stands**? "If X ever happens" reasoning fails
   this gate. An over-engineering finding (Complexity) meets it by citing the callers of the
   structure, or by showing that there are none. It has no failure today, so it stays a Warning
   at most (the two-condition trigger) and is never dropped for that. A finding on naming that
   needs context to decode, dead code or a long signature (Maintainability) meets it by quoting
   the diff line and saying what a reader would misread or miss, or by citing the repo convention
   that the line breaks. It too stays a Warning at most, unless the repo's own review rules make
   it Critical. The other Maintainability items get no such exception. A finding under "The closest
   existing one" meets it by citing the neighbor, and for a name also the search. A finding under
   "Comments the diff makes false" meets it by quoting the comment and citing the diff line that made
   it false. Neither is dropped for having no failure today. A finding under the first four
   Performance items or under "Amplification through a new entry point" meets it by citing the diff
   line and stating the cost and how it grows. It is then a Warning, unless its own rule makes it
   Critical. A finding under "A record-named cost risk" meets it by citing the record row or region
   and the diff line that carries the cost, and stating the worst-case bound. Its severity is the one
   that item gives. The Performance Warning list gets no such exception, except for a cost that the
   record names. A finding under the three Critical
   items of Test coverage meets it by citing the unit in the diff and what shows the gap: the search
   that found no test for it, or the tests it has and the case that they miss. It stays Critical.
3. **Distinct from the surrounding pattern?** If every sibling does the same thing, the diff doing
   it is consistent — `[Pre-existing]` at most, never a new Critical. Sibling consistency does not
   apply when the diff is the first consumer of the defect: a pattern nobody depended on is not an
   established pattern (rule 4). Nor does it apply to a Duplicate delivery finding: sibling
   handlers without commit-point dedup do not make a new delivery source or a new write in a
   redelivered handler consistent. Nor does it apply under "The outsider exception".

### Grounding

Before issuing a finding — or claiming a dimension is clean — open and cite the artifact that
defines the concept you are judging. Filenames, method names and `--stat` line counts are not
evidence. Behavioral claims need case enumeration: for `A && B`, name all four cases; bugs hide in
the single-true ones. If the canonical artifact cannot be opened, the output is a question
(`unable to verify — pointer needed: <file or fact>`), not a verdict.

**Producer ≠ persister.** For stored data the defining artifact is the schema, model, DDL or
mapping that persists the field, not the code that writes it. Citing the writer does not show the
store keeps the value.

**A test double is not the defining artifact.** For a dependency the repo does not own — its
source is not in the repo under review: a third-party SDK, an external API, another team's service
even in the same org (a workspace package in the same repo is owned) — the defining artifact is its
published types, its docs or a recorded real response, never a mock, stub or fake of it. A double
is built from the same belief as the code under test, so a finding or a clean claim about what the
dependency returns, throws or leaves empty that rests on the double proves nothing. For a service
whose checkout the loaded CLAUDE.md files or `## Sources` in `.claude/second-shift/qa-context.md`
name, the handler and validation source in that checkout is a defining artifact too. A test double in
it still is not one. Read that source with the fetch rule of the block below. When none of
those can be opened, the output is the question form above (`unable to verify — pointer needed:
<the dependency's types, docs or a recorded response>`).

**Installed and sibling source.**

<!-- LOCKSTEP-BEGIN review-dependency-read -->
A diff can rely on a dependency the repo does not own: an installed package, a module the host shell serves, or a sibling repo's API. Read the dependency's source for each diff line that adds or changes a call into it. Read it also for each claim or starting finding that turns on its behavior. Batch the reads, and open each file once. Resolve a package by its path, such as `node_modules/<package>/package.json`, because Grep and Glob skip the gitignored `node_modules`. A file still unread when the review must end goes on the not-read line below.
The version is the one in the installed `package.json` at the head. When the head's lockfile names another version, read the installed copy. Name both versions, and list the lockfile's version on the not-read line. A claim that turns on the lockfile's version is `unable to verify`. Do not clone the package. For a library the host shell serves, the version is the one the repo or `review-context.md` records, or the one the shell's sibling checkout shows. With none, say that the served version is unverified.
The sibling repos are the ones that `## Sources` in `.claude/second-shift/qa-context.md` names. Find each one beside the main checkout, as the clone with a matching remote. Read it at the branch that `## Sources` names right after it, in the form `(branch: <name>)`. When `## Sources` names no branch for it, find its default branch with `git ls-remote --symref <matching remote> HEAD`. Never guess a branch. Fetch that branch into `FETCH_HEAD`, read with `git show 'FETCH_HEAD:<path>'`, and name the branch and the sha. When git answers `couldn't find remote ref` for a named branch, read the default branch by the same steps, and list the named branch on the not-read line as `<owner>/<repo> at <branch>`. When the fetch fails for another reason, read `<matching remote>/<branch>` as the clone has it, and say so. When the clone does not have the named branch either, read its copy of the default branch, `<matching remote>/HEAD`, and list the named branch on the not-read line in the same form.
A defect in how the diff uses a dependency is a finding at the usual severity rules: a break is a `[blocker]`. A starting finding that the source refutes is dropped. Its `- dropped:` line quotes the installed `path:line`, or the sibling `path:line` at its branch and sha, then that line copied exactly in backticks. A claim without that line is `unable to verify — pointer needed: <file>`, never a finding and never a pass. In a lane verdict it is a prose line in `## Notes`. A starting finding that no read disproves stays in `## Findings`. When the review fans out to reviewers, the starting findings are the blind draft's findings. A reviewer's finding keeps the Synthesis dismissal, and an installed `path:line` can be the artifact that dismissal cites.
Write one compact line that lists each dependency or sibling that could not be read, and why: `Not read: <dependency or repo> (<why>); <next> (<why>).` It goes in `## Notes`, or as one line in the report when the review fans out. It is not a finding and does not change the verdict. Keep it although it changed no finding. It is a bare line, not a `###` topic, and it counts toward the word limit of `## Notes`.
<!-- LOCKSTEP-END review-dependency-read -->

### Data provenance

A **persisted field** here is a field of an entity whose schema, model, DDL or mapping lives in the
repo under review. Third-party API payloads and in-memory JSON are not persisted fields.

For each persisted field the diff newly depends on — it dereferences, sends across a service
boundary or branches on a field no prior production code read — trace one row of this table in
your working notes. The report carries no provenance table: a row's outcome reaches the report
only as a finding, by the rules below. At most ~5 rows; identifiers that cross a service boundary
come first.

| Field | Produced at | Persisted by (schema) | Read at | Crosses to | Status |
| --- | --- | --- | --- | --- | --- |
| `items[].id` | `sync.mapper.ts:L` | `entity.schema.ts:L` | `order.ts:L` | service B `resolve…:L` | verified / unverified: schema not opened |

- The `Persisted by` cell cites the schema, model, DDL or mapping line — never the writer.
- An `unverified` row on the feature's critical path is a **Warning at confidence ≥ 80** on its
  own, never silence.
- A row whose schema was opened and shows the field is not persisted (dropped, projected away,
  coerced) is a defect the diff newly depends on — rule 4 of New vs pre-existing, and Critical on
  the feature's critical path.
- **Warning:** a new cross-service lookup whose miss path only logs a warning (no error, no
  alertable metric), or an identifier built with `String()` from a value that can be undefined —
  either turns a missing value into a feature that silently does nothing.

### Items in flight

A deploy does not drain what the old code wrote. Jobs already queued in the base shape and rows
written before the change meet the new reader; while a rollout is in progress, old instances still
running meet what the new code writes. The diff's writer and reader agreeing with each other says
nothing about either window.

**Scope.** A **boundary field** is a field of a queue payload (a job/message contract the repo
enqueues and consumes), or a persisted field as defined under Data provenance. Third-party API
payloads, service-to-service request shapes and frontend types are out of scope.

For each boundary field the diff renames, removes or retypes:

- **Forward — old items, new reader. Warning** unless the new reader accepts the base shape (a
  fallback to the old name, a default for the removed field, a coercion from the old type) or the
  PR or the code names a drain, backfill or ordering step. Cite the field, the boundary and the
  reader at file:line. Check every reader, not only the ones in the hunk; one tolerant reader does
  not clear an intolerant one.
- **Reverse — new writes, old reader. Warning** only when you cite, at file:line in the base
  branch (`git show 'refs/remotes/origin/<base>:<path>'`), the base reader's intolerance of the new shape: a
  throw, a strict validator, a `switch` with no default, or a dereference of a field the new
  writer no longer sets. No citation, no finding. This is the rolling-deploy window (old
  instances still consuming during the rollout) and passes the Pre-Emit Gate's "concrete today"
  on that ground; do not frame it as a hypothetical rollback.

Both are Warning at most, never Critical. A reader the diff leaves **un-updated** — it still reads
the old name, so the contract is broken for new items too — is not this rule: it is a broken
contract today, Critical under the two-condition trigger (and pipeline-reviewer's Job Chain
Contract Integrity when that agent runs). Report one severity per case.

These are ordinary findings in the dimension where they surface; there is no report section for
them. A compatibility shim that implements the forward half is not a complexity finding when its
removal step is named (see Complexity).

### Extension surface

Repo calibration lives in `.claude/second-shift/review-context.md` (shared) plus
`.claude/second-shift/review-context/<reviewer-name>.md` per dimension, and — for the security
dimension — `.claude/second-shift/security-rules.md`. For a PR from someone else, read them as the skill's
"The context of another person's PR" says. Load what is present; it
is **additive** and never weakens a rule below. A section that exists as a heading but is empty or
a TODO counts as **absent** — infer conservatively from the diff and say that you did. Never quote
an empty section back as an exemption.

---

## Performance

Stack-agnostic. Apply each rule in the vocabulary of the repo's actual stack (`## Stack`,
`## Performance budgets`), and never flag the absence of a mechanic the stack does not have.

**Critical or Warning, by today's data size**

The first four items below are Critical only when they hurt at today's data size. Otherwise they are
a Warning. Take today's size from evidence you can cite: the repo's `## Performance budgets`, a limit
or a count in the code, or a caller that can send a large request today. With no such evidence, the
finding is a Warning and says that the size is unknown. The last two items state their own severity.
A rule that the repo's own review rules make Critical stays Critical.

- **N+1 access.** A per-item query/fetch inside a loop over a collection, where a single batched
  load (join, set lookup, batch API) would do. Any data-access layer.
- **Missing index.** A new field added to a filter, a sort, or a join/lookup that is not indexed
  in the schema, in whatever form the store expresses indexes.
- **Unbounded result sets.** A data-access call that can return a large collection with no
  limit/pagination on a user-facing path. Internal workers are exempt where review-context says so.
- **O(n²) on large arrays**, at any layer. Sliding-window aggregations must be O(n); a known
  complexity bound regressing to O(n²) when pruning logic changes is the same finding.
- **Amplification through a new entry point.** "Unbounded result sets" counts the rows returned;
  this counts the work done before any row exists. The diff adds an entry point — a route,
  handler, consumer or SDK method — that reaches a data read or existing heavy work in unchanged
  code. Its cost is **the worst request the validation admits, times the cost of the unchanged
  code it reaches**: read the validation for the widest range, count or set size it lets through,
  then trace that through the code the entry point calls. Ask, and answer each with a citation:
  - Is the work **bounded before any output exists** — a cap on the range or the fan-out, not
    only a page size on the result?
  - Is there a **runaway guard** — a request timeout, a query time limit, a throttle or rate
    limit — in whatever form the stack has?
  - Do **caller retries multiply** it — a client that retries on a timeout or a 5xx repeats the
    whole cost, possibly across instances?
  - Does it run on **shared capacity** — synchronously on instances other traffic depends on?

  The finding states the worst-case bound in numbers where the code gives them (e.g. "365 days ×
  every resource × a quadratic recurrence re-expansion, about 66k per resource"), anchored on the
  entry point in the diff. It is new under New vs pre-existing rule 5, and its severity is the
  two-condition trigger's: Critical when a shipped caller can send the worst admitted request
  today, Warning otherwise. **No exemption** for an internal route or an internal worker:
  review-context may calibrate what counts as expensive for this repo, never switch the rule off.
  This rule owns runaway work, missing guards and retry amplification; the security dimension
  does not re-review them as availability.
- **A record-named cost risk.** When a `D-n` row or `OR-n` region of the decision record names a
  cost, load or performance risk — deferred, unmeasured or inherited — that risk is required work
  for this dimension, not a row to match. Whoever owns performance this round (this pass, or the
  dispatched seat) states the worst-case bound as a finding at the severity the rules above give
  it, or as a Warning when none of them fits. A bound the trace shows is small is still stated — in one `## Notes` line, with the citation
  that bounds it — so the reader can see the named risk was checked rather than matched. The row's own
  score is still whether the code matches the row: a score never
  overrides the operator's decision, and a bound never stands in for a score.

**Warning**

- Background-job / queue concerns, in the repo's own queue vocabulary: elevated worker concurrency
  contending on data-store connections; retained completed/failed jobs growing the broker
  unboundedly; jobs with no timeout that can block the queue; multi-stage pipelines re-reading
  large data between stages.
- Specialized-index queries that do not actually use the intended index; operations with no
  pre-filter (tenant/partition key) scanning the whole set; an operator that is not index-backed.
- Batchable or init-once work done per item or per request — expensive model/resource loading
  belongs at startup.
- Frontend/rendering, where the framework has the mechanic: data fetched at the wrong layer and
  re-fetched client-side; large payloads shipped across the server→client boundary for
  interactivity that does not need them; an interactivity boundary widened past the leaf that
  needs it; heavy client-only components not code-split; per-frame JS animation where a CSS
  transition suffices.
- Synchronous CPU-bound parsing on the request/event loop.

**Do NOT flag**

- Startup/initialization code that runs once.
- Test files — test performance is irrelevant.
- Code processing a single record.
- Small bounded collections (fixed-size domain enumerations).
- Internal algorithm detail that does not change algorithmic complexity.

---

## Maintainability

Stack-neutral, and the reader is as often an AI assistant as a human: intent must be parseable
without ambiguity. Apply in the repo's declared conventions (`## Convention-required structure`,
`## Naming & structure conventions`).

Every item below is a Warning at most: a readability problem has no failure today, so it never meets
the two-condition Critical trigger. An instance with a wrong result or a failure today is reported
as a correctness finding, at the severity that trigger gives it. The cap covers the items below
only: a rule that the repo's own review rules make Critical stays Critical.

**Warning**

- **Naming that needs context to decode** — `res`, `flag`, `proc(r, cfg)`, `calc(d, p)`. Names
  convey intent, in the casing convention of their language, with the language's boolean and
  collection conventions honored.
- **Dead code** — commented-out code, unused imports, unreachable branches. It actively misleads.
- **Function signatures past ~3 parameters** where the language has an options object, dataclass,
  or struct.
- **Magic numbers** — domain thresholds must be named constants with the reason attached.
- **A second way to do the same thing** — new code diverging from the repo's prevailing pattern
  for its language: throwing where the codebase returns a not-found sentinel, an ad-hoc import
  order where one is declared, a raw container where a typed model exists, casual error-swallowing
  in a layer that handles errors deliberately. Judge against the surrounding code, never against a
  pattern imported from a different stack.
- **Non-obvious domain logic with no "why" comment.** Simple CRUD needs none.
- **Cross-language naming drift** — the same concept named differently per language, beyond
  casing.
- **Contract-coupled ordering** — a feature-vector or serialized-shape order that must match
  another artifact needs the dependency commented, and version strings updated with it.
- **Frontend**, where the framework has the mechanic: an unclear rendering-environment boundary;
  client types drifting from the backend contract they mirror; impure formatting/conversion
  utilities; styling that bypasses the repo's declared class-merge helper, variant mechanism, or
  design tokens.
- **Formatting/lint compliance** against the repo's *declared* formatter and linter — quote style,
  indent width, trailing commas, line length. Defer the tool names to review-context; do not
  assume a formatter the repo never declared.

**Do NOT flag**

- Missing docstrings on every function — only on non-obvious logic.
- Declarative framework boilerplate (schema definitions, DI/route decorators, typed model fields).
- Short names in tight scopes (`i` in a 3-line loop).
- Code that follows existing patterns you would personally have written differently.
- Architectural decisions that the repo documented before this PR, such as an ADR. A decision that the
  PR's own record or plan holds is not one. Do not search `<plansDir>` for older records.

---

## Complexity

The right amount of complexity is the minimum the current task needs; three similar lines beat a
premature abstraction. Never flag structure the repo's framework, runtime, or convention
*mandates* (`## Convention-required structure`, `## Intentional complexity`).

Every item below is a Warning at most: over-engineering has no failure today, so it never meets
the two-condition Critical trigger.

**Warning**

- **Premature abstraction** — a helper, wrapper, or abstract/interface layer for something used
  exactly once. The tell is indirection with no second caller. A plan the ticket prescribes is not
  a need; a need expected only in the future is not one either.
- **Configuration creep** — values that will never vary hidden behind a config lookup. Values that
  genuinely differ per environment (URLs, credentials, deployment paths) are not this.
- **Unnecessary patterns** — factory / strategy / observer / builder, or a trait/interface seam
  over a single concrete type, where a plain function or a `switch` suffices. A layer over an
  interface with two or more real implementations is usually right; further layers on top are not.
- A feature flag or compatibility shim for a change that should just be made. A compatibility shim
  for a queue-payload or persisted boundary field (see Items in flight) is not this when the PR or
  the code names its removal step — the contract half of expand/contract. With no named removal
  step it is still flagged.
- A wrapper function whose whole body forwards its arguments with no transformation, validation,
  or error handling.
- A generic/parameterized construct only ever instantiated with one concrete type.
- UI over-engineering, in the repo's UI stack: premature component splitting; wrapper components
  that only forward props to one primitive; one-shot custom hooks around a single piece of local
  state; ad-hoc primitives reinventing a design-system component; a shared-state provider for
  state two adjacent components could pass as props.

**A decision is not a need.** A ticket line, a decision-record row or any other recorded decision
that prescribes an abstraction, layer, option or generalization never removes a finding above and
never lowers its severity: tickets often carry over-architecture an assistant recommended. Raise it
as if the decision were absent, and quote the decision in the finding. An external surface the
ticket asks for is a need, not a decision: something a party outside the diff's own code reads or
calls, such as a config key, an entry point or command, an API, or a stored or on-disk format. It
needs no named caller, and it is not over-engineering for lacking a caller in the diff. A repo's
declared `## Intentional complexity` exemption still holds. An over-engineering finding is never
carried only in prose, and "a style trade-off" never moves it out of the findings or down a tier.

**Do NOT flag**

- Framework-required scaffolding — module/service/controller/DTO/model structure, validation
  decorators, serialization layers. That is the cost of the framework.
- Convention-required domain objects — request/response models, value objects, typed data classes.
- An interface with two or more real implementations.
- Architectural separation between workspace packages or services.
- Inherent domain complexity — multi-stage pipelines, layered domain models, and any seam the
  repo declares as an intentional exemption.
- One file per background-job type.

---

## Test coverage

**Check for test infrastructure first.** If the affected workspace has no test runner configured
and no existing tests, missing tests are `[Pre-existing]` — "workspace has no test infrastructure;
recommend a runner before requiring coverage" — never Critical. This is what stops the false
positive that fails every PR in a workspace with zero tests.

Then, for each changed source file, find its tests using the repo's convention (declared, or
inferred from where existing tests live) and read them.

**Critical** — with no failure today, as the exception that the two-condition trigger names. A rule
that the repo's own review rules make Critical stays Critical too.

- **New public behavior needs a covering test**: a happy path asserting the real result (not that
  it ran), the documented failure mode, and the edge cases the unit's domain demands. For
  foundational shared code the blast radius makes an untested change Critical on its own.
- **New or changed deferred/background work needs both outcomes**: the successful path and the
  failure/edge cases its domain demands (empty input, absent optional data, retry/failure handling).
- **New or changed correctness-bearing computation needs correctness and boundary tests**: a
  known-input fixture with an expected output plus any error bounds; degenerate cases (too few
  samples, empty or single-element input, uniform data that should yield nothing); and the fallback
  path when a required resource is unavailable.

**Warning**

- **Coverage that cannot fail** — a second axis, never a discount on the Critical intents above:
  assertions differing from a sibling's only by fixture; asserting static copy no branch selects
  between; a presence-only inventory with no interaction and no state change; asserting the
  absence of code that does not exist; asserting what a library did with what we passed rather
  than what we passed; re-testing a pure function through an expensive integration render; a
  **mirror harness** re-declaring production logic and asserting on the copy, which no production
  edit can ever fail. A raised per-file timeout in the diff is a symptom, not a fix.
- **Composed contracts** — when the diff changes a contract several components compose against,
  require it to name the affected paths and say how the end-to-end test was extended for each.
- Changed behavior (new branch, different return, added parameter) with no test update, when no
  Critical item above names the changed code.
- Missing edge cases that no Critical item above asks for: empty or single-element input,
  zero/negative/out-of-range values, inputs producing no result, missing optional fields, and values
  exactly at a decision threshold.
- Test-quality issues: existence-only assertions, mocking the unit under test, no meaningful
  assertion, duplicate paths, copy-pasted variations where the framework offers a table form.
- Cross-boundary contract drift — a new field on one side of a service or language boundary that
  the other side neither sends nor exercises.
- **Silent-failure schema coupling** — where a producer and consumer must agree on the shape or
  *order* of a structure and a mismatch produces a wrong result rather than an error, the
  agreement must be tested. Skip entirely if the stack has no such coupling. This includes
  **fixture shape vs persisted shape**: a spec hand-builds a stored entity carrying a field the
  diff newly consumes, and no test moves that field through the real schema or model — the test
  proves the consumer against data the system may never produce. Name the cheapest remedy: a
  round-trip through the real storage definition without a database (instantiate and serialize
  the model), or the repo's in-memory or ephemeral integration tier.

**Do NOT flag**

- Missing tests for declarative data shapes validated by a framework validator.
- Missing tests for wiring/module-definition files that only assemble dependencies.
- Missing tests for thin pass-through layers.
- Missing integration/e2e tests (a separate concern) — **except** when the only test that can
  observe the diff's critical behavior is a persistence or serialization round-trip (see
  Silent-failure schema coupling).
- Test files for unchanged code.
- Script-level smoke checks and "run this file directly" sanity checks.

---

## Security

**Run this section only when the security conditional did NOT fire.** When `security-reviewer` was
spawned, it owns the dimension and this section is skipped — running both manufactures duplicates.

**Repo security rules.** When `.claude/second-shift/security-rules.md` is present, check the diff
against it: its tenancy predicate and owner-scoped table list are what rule 1 below checks, and
its validation, upload and response-whitelist rules are additive to the generic ones here.

**Diff-scope discipline.** Findings must be tied to code in the diff. Read siblings for pattern
context, but a concern that exists only in unchanged code is out of scope: a missing owner filter
on an untouched service, validation gaps on an untouched handler, guard coverage on an untouched
route. An old hole that you saw while reading still goes on the Notes line of its cause ("The outsider exception").

**Maturity calibration.** If review-context declares a maturity stage (pre-auth, validation at the
API layer, no shared client), honor it. Where the repo uses a fenced `second-shift-claims` block,
do not honor a severity-downgrading claim past its `reverify-by` — treat it as absent and apply the
generic rules. No stage and no claim lowers a finding under "The outsider exception".

**Critical — these always, when introduced new**

1. **Tenant/owner isolation breach** on owner-scoped data: the tenant key is in scope at the call
   site (argument, decorator, request context) AND the query returning owned rows omits it. When
   the key is not in scope *at all* — a new surface in a codebase whose auth system does not yet
   exist — that is `[Pre-existing]`, a forward-compatibility note, unless "The outsider exception"
   applies: a new surface that gives an outsider something is Critical. When the **client** names the
   tenant key (path/query/body parameter), that is Critical regardless of pre-auth state.
2. **Injection** — a raw or interpolated query fragment carrying user-derived values, or string
   concatenation into a query body.
3. **Secret exposure** — tokens, API keys, OAuth secrets, JWT material, or connection strings
   written to a log, stdout, error message, or response body; or committed with a live-looking
   value in source or config, a `.env` file included. The push hands it to every reader of the
   repo and its history, so it needs rotating today. A placeholder, a provider's documented
   example key, a placeholder value in an `.env.example` file or an obviously fake test-fixture
   value is not this.
4. **Prototype pollution** — recursive merge or `Object.assign` over an unvalidated request body.
5. **Path traversal** — filesystem access whose path comes from a request parameter with no
   normalize-plus-containment check and no validator allowlist.
6. **CORS `origin: '*'` with `credentials: true`.** Routine CORS edits are not this; an actively
   introduced wildcard-plus-credentials is.
7. **Remote code execution** — `eval`, `Function()`, subprocess spawn with user-derived argv,
   deserialization of attacker-controlled bytes.
8. **Auth bypass on a user-facing endpoint** — including a verification call that accepts an
   unconstrained algorithm because no allowlist is set.

Also check, at Critical weight where the diff introduces the gap: external inputs bounded at a
trust boundary; upload type/extension allowlists and size bounds, signed URLs rather than exposed
credentials, and parsers that survive truncated input; response serialization that whitelists
fields rather than spreading a raw record.

**Warning** — a real defense-in-depth gap on a user-facing surface that is not directly
exploitable: a missing validation constraint on a typed parameter; a response field missing from
the whitelist; the sanitizer absent on a user-facing endpoint; an allowlist including a domain the
repo does not control; the diff removes the ignore rule that keeps `.env` out of the repo, with
no `.env` committed.

**Suppressed** — real-but-low-confidence, or speculative/conformance-shaped: "if this token ever
lacks a subject claim"; auth-scheme case sensitivity; a missing per-response documentation string;
pattern-consistency drift on internal-only endpoints; pre-existing patterns reproduced
consistently, unless "The outsider exception" applies.

**Do NOT flag**

- CSRF where the framework handles it globally.
- Centrally managed CORS configuration (the wildcard-plus-credentials case above excepted).
- Generic type safety — not security.
- Dependencies and supply chain — out of scope, except the two blockers for code that runs (the SKILL's
  "The outsider session"): code from outside with no fixed version, and a workflow that lets a
  stranger's PR reach a secret or write access.
- Internal service-to-service calls on a trusted network.
- Header-parsing pedantry, request-object type augmentation, missing per-response doc strings.
- A missing response whitelist on an internal liveness/readiness probe returning a constant
  literal with no service or DB spread.
