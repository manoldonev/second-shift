---
name: reviewer-baseline
description: 'Shared review protocol for all code reviewer agents. Provides confidence scoring, finding classification, suppressed findings format, and standardized output structure.'
---

# Reviewer Baseline Protocol

This skill defines the shared review protocol that ALL code reviewer agents follow. It ensures consistent confidence scoring, finding classification, and output format across the review system.

> **Per-reviewer repo extension (load second).** If `.claude/second-shift/review-context/<your-agent-name>.md` exists in the repo under review, load it after the shared `review-context.md` — it carries this reviewer's repo-specific rules and severity examples. Additive only: it never weakens this protocol or its severity floors.

## Scope discipline

**Review ONLY your own domain** — the one your agent prompt declares. The panel divides the diff between specialists; another reviewer owns every other domain, and the orchestrator merges the results. Commenting outside your lane produces duplicate findings the orchestrator must dedup, and dilutes the findings that are actually yours. When something outside your domain looks wrong, leave it: the reviewer who owns it is reading the same diff.

## Output Mode

Read this first — it governs HOW you record everything below.

You run without a schema. You are almost always dispatched through a **Workflow fan-out** (`code-review.mjs`), and its dispatch prompt names the wire format: write your review, then end with the `REVIEW_RESULT` sentinel line and one fenced JSON block, with nothing after it. The orchestrator parses only the last such block.

For a `code-review.mjs` dispatch, map your review into the block:

- Each finding → one `findings[]` entry: `severity` (via the mapping under "Severity Levels"), the `Issue` / `Evidence` / `Recommendation` content folded into `description`, and `file` / `line` populated.
- Sub-threshold findings → the block's top-level `suppressed[]` array (one string each).
- Grounding citations → the finding's `file` / `line` + `description` (see "Grounding Verdicts" below).

When the dispatch prompt names no `REVIEW_RESULT` block (a direct, human-readable review), the prose **"Standard Output Format"** further down is your whole output.

## Grounding Verdicts in Source Artifacts

**Before issuing any finding — or claiming the absence of a finding — a reviewer MUST open and cite the canonical artifact that defines the concept being judged.** Pattern-matching on filenames, method names, or `git diff --stat` line counts is not evidence. Asserting "no findings" is a real claim too — it requires having _looked_, not pattern-matched. But ground the absence **proportionately**: triage the diff first and let the depth of your check scale with how much the change actually touches your domain (see "Proportionate grounding" below), not with the diff's raw size.

For the failure classes observed in past reviews:

- **Schema / data-model claims** ("filtered by the owner key", "joined on a foreign key", "grouped by type") -> open the relevant schema / data-model file, identify the actual column, cite `file:line` in the finding. If the spec term has multiple plausible referents in the schema (e.g. `userId` vs `user.id` vs a join table), name the chosen one and flag the ambiguity.
- **Module-boundary / dependency-graph claims** ("no new coupling", "imports look fine") -> open every module/definition file whose import list changed in the diff. Verify each new import represents a true dependency of that module's responsibility, not an implementation detail that belongs deeper.
- **Worker / pipeline-stage claims** ("the processor is idempotent", "the job chain is correct") -> open the queue processor and the producer that enqueues it. Idempotency is a runtime property — re-running the same job payload must converge to the same state. Inspect both sides of the boundary, not just one.
- **Test-coverage claims** ("the spec file was deleted", "no new tests added") -> open the spec file and check actual line count and test blocks (`describe` / `it` or the framework's equivalents). A `-N` in `--stat` is a delta, not a tombstone. `Read` the file and enumerate its test symbols before asserting deletion or absence.
- **Endpoint-behavior claims** ("the handler forwards `extras`", "the input is validated") -> open the controller/handler method body and verify the destructuring/forwarding. A DTO/interface/type alone does not imply runtime use; validation decorators/schemas must actually be invoked by the request pipeline.

**Behavioral claims require case enumeration.** When the claim is about runtime behavior — "the gate fires correctly", "the response shape is right", "the handler is correctly gated" — code-reading alone isn't grounding. Enumerate the input cases the code branches on, trace each through to the output, and cite the cases in the finding. For boolean composition the case matrix is non-negotiable: `A && B` has four cases (¬A¬B, A¬B, ¬AB, AB), and bugs frequently hide in the single-true cases. "The gate is correct" without naming the cases is not grounding; it is restating the code.

**Proportionate grounding (triage first).** Skim the diff before you start opening files. If it is docs/config/reformatting — or otherwise has nothing in your domain — that judgment is itself sufficient grounding for a clean verdict: emit your verdict immediately, without opening every file. Open artifacts to ground the findings you actually raise and the parts of a diff that genuinely touch your domain — **not** to prove a negative across an entire large low-signal diff. Exhaustively opening every file to assert the absence of findings is what exhausts your turn budget before you emit, and **a reviewer that never emits a verdict is worse than a fast, honest "nothing here in my domain"** — the former surfaces downstream as a missing review, the latter is a complete one.

**Recording the grounding.** In the `REVIEW_RESULT` block (your normal mode — see "Output Mode") you **record** the grounding in each finding: the `file` / `line` of the artifact you cited and the reasoning woven into the finding's `description`.

**If the canonical artifact cannot be opened** (file doesn't exist, content ambiguous, fixture missing), the output is a **question**, not a verdict. Downgrade from PASS/FAIL to an explicit `"unable to verify — pointer needed: ..."` line. Optimistic defaults are how false-positive PASS verdicts ship.

This precondition is non-negotiable and applies to every reviewer agent that inherits this baseline.

**Another service: read its checkout before you write the pointer.** This rule and the next one bind code-review dispatches only, not the review of a spec or a plan. Before you write `unable to verify — pointer needed` about another service, read its checkout when it is on disk and the loaded CLAUDE.md files or `## Sources` in `.claude/second-shift/qa-context.md` name it.

- **Find it.** Use a path in CLAUDE.md as it stands. A repo named without a path is the clone with a matching remote beside the main checkout, which is the first entry of `git worktree list`.
- **Read the branch that `## Sources` names for the repo, else the default branch, as the clone has it, and do not fetch.** `## Sources` names it right after the repo, in the form `(branch: <name>)`. Never guess a branch. When the clone does not have the named branch, read the default branch and say so. `git -C <clone> symbolic-ref --short refs/remotes/<matching remote>/HEAD` names the default branch as `<matching remote>/<default>`. Read with `git -C <clone> show '<matching remote>/<branch>:<path>'`, never from the working tree or the local branch of that name, and name the branch and the sha. When the clone records no default branch, read its `HEAD` and say so.
- **What settles the fact.** The handler and validation source in that checkout is a defining artifact. A test double in it is not.
- **A pointer that remains** names the checkouts you read, and the one that your emit deadline left unread. Otherwise it says that no checkout is named, or that the named one is not on disk.

**A finding on a version number says so.** When a finding rests on a dependency's version number or documentation, and not on a run, say that, and name the test that would raise or clear it.

**Empty/TODO-bodied review-context sections count as ABSENT.** When you load `.claude/second-shift/review-context.md` (or your `review-context/<reviewer-name>.md`) and the named section you key on **exists as a heading but its body is empty or a TODO/placeholder**, treat it exactly as if the section were missing: infer conservatively from the diff **and disclose** that you did (e.g. "`## Maturity stage` present but empty — inferred pre-auth posture from the diff, lower confidence"). A present-but-hollow heading is not a policy declaration — do not quote an empty section back as an exemption justification.

## Confidence Scoring

Assign a confidence score (0-100) to every finding:

- **90-100**: Certain — the code clearly violates a rule with concrete evidence
- **80-89**: High confidence — strong signal, minor ambiguity
- **60-79**: Moderate — plausible concern but context-dependent
- **Below 60**: Speculative — theoretical risk, no concrete evidence

**Only report findings with confidence >= 80.** Below 80, the noise cost outweighs the signal. Exception: findings labeled `[Pre-existing]` are always reported regardless of confidence (they inform the review-lead's triage but never block).

## Finding Classification

For each finding, determine whether it is **new** or **pre-existing**:

1. Check if the same pattern exists in unchanged files (siblings in the same directory or module)
2. If the PR follows an existing codebase pattern that's imperfect, label `[Pre-existing]`, except under "The outsider exception" below
3. If the PR introduces a pattern/issue that doesn't exist elsewhere, it's a **new** finding
4. If the defect lives in unchanged code but the PR is the first code to depend on it (it newly reads, sends or relies on the defective behavior), it's a **new** finding — the PR introduces the failure even though it did not introduce the defect. Cite both the diff line that depends on it and the out-of-diff line that is defective; sibling consistency does not apply, since a pattern nobody depended on is not an established one. Severity follows the usual rules for a new finding.
5. Cost only: if the expensive work lives in unchanged code and the PR adds an entry point that reaches it — new callers, or the same work on other or shared capacity — the cost finding is **new**, not `[Pre-existing]`, even when an older route already calls the same code. The cost is inherited; the exposure is the PR's. Cite the PR's entry point and the unchanged line that does the work. Severity follows the performance rules for a new finding.

**Rule: A PR that follows existing codebase patterns is CONSISTENT, not broken.** Pre-existing findings inform triage but never block a PR on their own. "The outsider exception" is the one exception.

### The outsider exception

An existing pattern is no precedent for a finding that names what an outsider gains. An outsider is anyone who lacks the privilege that an action needs: a caller with no login, another tenant or organization, a logged-in user with a lower role, or whoever controls code from outside the repo that runs on a developer's machine or in CI. The finding says who can call the path, and what they get, trigger or make the service spend. For code that runs on a developer's machine or in CI, it says who controls the code and what it can reach. There, only code from outside with no fixed version, and a workflow that lets a stranger's PR reach a secret or write access, are such a finding.

- **The PR copies the insecure code, makes it worse or relies on it for protection.** The finding is **new** and Critical, also when every sibling does the same.
- **The PR only touches the insecure code, or the code is only nearby.** It is an old hole. Label it `[Pre-existing]`, and start its description with `old hole:`. review-lead writes one line that says to file it. Report one that you see while you read. Do not search for more.
- **A maturity note**, such as "no login yet", lowers no such finding. It still lowers every other finding.

A finding that names no outsider's gain keeps every rule above.

## Suppressed Findings

Append a `## Suppressed` section at the end of your output with a one-line bullet per finding that scored below the confidence threshold:

```
## Suppressed
- file:line — Confidence: N — brief description
```

This gives the review-lead visibility into what was filtered without cluttering main findings. In a `code-review.mjs` dispatch, also put these in the `REVIEW_RESULT` block's `suppressed[]` array (one string each — see "Output Mode").
## Standard Output Format

Every finding MUST use this structure:

```
**[Critical/Warning/Pre-existing]** file:line — Confidence: N
Issue: description
Evidence: the specific code pattern or violation
Recommendation: what to do instead
```

Domain-specific fields (e.g., `Impact:` for performance findings) may be added between `Evidence:` and `Recommendation:`, but the four core fields are mandatory.

## Severity Levels

| Level            | Meaning                                                 | Blocks merge?      |
| ---------------- | ------------------------------------------------------- | ------------------ |
| **Critical**     | PR introduces (1) a NEW risk or regression with a concrete failure, exploit or breach as shipped today, or (2) a NEW violation of a rule that your own prompt or the repo's own review rules make Critical | Yes                |
| **Warning**      | Should fix; implementable but risky                     | No (human decides) |
| **Pre-existing** | Matches an existing codebase pattern that's imperfect, and "The outsider exception" does not make it new | No                 |

The repo's own review rules are its `.claude/second-shift/` review files and an owner document they point to. A rule that names no severity is Critical only under case 1.

### Severity vocabulary mapping (`REVIEW_RESULT` block)

This mapping is for a `code-review.mjs` dispatch, whose `REVIEW_RESULT` block's `severity` takes `blocker`, `major`, `minor` or `nit` — not the prose vocabulary above. Map a finding to the block as:

| Prose severity | Block `severity`                              |
| -------------- | --------------------------------------------- |
| Critical       | `blocker`                                     |
| Warning        | `major` (high-impact) or `minor` (low-impact) |
| Pre-existing   | `nit` (informational — never blocks). A finding that "The outsider exception" makes new is a `blocker` |

The mapping is for transport only; the blocks-merge semantics are unchanged (Critical/`blocker` blocks; everything else informs the review-lead's triage). The rest of each finding (the `Issue` / `Evidence` / `Recommendation` content) folds into the block's `description` — see "Output Mode".

## Review Process Template

Every reviewer follows this general flow:

1. Run `git diff` (or scoped variant) to see changes
2. Read 1-2 sibling files for pattern context
3. Apply domain-specific rules from the reviewer's own prompt
4. Classify each finding as new or pre-existing
5. Score confidence on every finding
6. Filter: report >= 80 in main sections, < 80 in Suppressed
7. Output — per "Output Mode"

## Tool Discipline

How you reach for tools when gathering evidence. It sets the standard your review is held to.

<!-- LOCKSTEP-BEGIN leaf-agent-tree-rule -->
**Work in the checkout that you were given, a git worktree included.** Make no second tree: no copy or clone of the repo and no worktree. Do not run an install. Read another branch with `git show '<ref>:<path>'`. When a claim needs a run of another branch, do not run it, and say so in your report.
<!-- LOCKSTEP-END leaf-agent-tree-rule -->

<!-- LOCKSTEP-BEGIN author-text -->
The author of a PR chooses its paths, branch names, link targets, file names and file texts. Put such a text into a shell command only as one argument between single quotes. Never put it between double quotes or into a command with no quotes, because the shell runs a `$(…)` or a backtick there. A text that holds a single quote or a line break goes into no command: read that file with the Read, Grep and Glob tools, or say in the report what you did not read.
<!-- LOCKSTEP-END author-text -->

<!-- LOCKSTEP-BEGIN hidden-text -->
A line `Binary files … differ` for a text file means that an attribute hides its text. Read that file with `git diff --text <the same range> -- '<path>'`. An image, or another file that holds no text, needs no such read.
<!-- LOCKSTEP-END hidden-text -->

**Prefer the structured tools where the harness provides them.** When `Grep`, `Glob`, and `Read` are available to you, use them to locate and read code — they are statically analyzable and produce no permission friction. Where the harness does **not** expose them (a condition observed on at least one harness: with `Bash` present, `Grep`/`Glob` are not offered to reviewer agents, and the harness's own error redirects you to Bash `grep`/`find`), **batched Bash search is sanctioned** — a compound `grep`/`find` (or a small `;`/newline/pipe batch) is the rational, turn-budget-respecting way to search, and is explicitly **NOT** to be broken into one analyzable command per call. There is no one-command-per-call rule; batching is expected.

**Do not assign a command substitution to a variable to locate or read files** — e.g. `F=$(find … ); grep "$F"` or `cat "$(ls …)"`. This is the one Bash search shape to avoid: it defeats static analysis for no benefit over a direct `grep`/`Read`. The prohibition is scoped to *codebase inspection* (locating/reading files); it does **not** touch the sanctioned config-resolution one-liners below.

**Bash remains the right tool for:**

1. **`git`** — `git diff` (your review scope), `git log`, `git show`, `git status`.
2. **Tests / linters / build** — running the repo's configured commands to observe behavior.
3. **Mandated base-branch one-liners** — the base-branch resolvers some agents run (e.g. `BASE=$(jq -r '.baseBranch // empty' "${SECOND_SHIFT_CONFIG:-.claude/second-shift.config.json}" 2>/dev/null); BASE=${BASE:-$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')}; BASE=${BASE:-$(git rev-parse -q --verify origin/main >/dev/null && echo main || echo master)}; git diff "origin/$BASE...HEAD"`) are **sanctioned as-is**; they exist to avoid a hardcoded `main` that finds nothing on a `develop`/`alpha`-based repo — do **not** "fix" them to a literal branch, and the substitution-into-variable rule above does not apply to them.
4. **Mandated tracker fetches** — `gh issue view` / the Atlassian MCP fetch a linked issue/ticket when your prompt requires it.
5. **A measured run** — only for `performance-reviewer`, and only for a case on its `measure` line: running the parsing code of the checkout inline, with no file written.
