---
name: translation-plan-review
description: 'Shared checks for the two translation-plan reviewers: component-resolution suitability, placement, analog suitability, state-to-code wiring, file coverage and the Decision Ledger, with the deltas to the reviewer baseline and the verdict rule. Loaded by figma-faithful-plan-reviewer and design-faithful-plan-reviewer through their skills: frontmatter.'
---

# Translation-plan review

The part of the checklist that both plan reviewers share. Your agent file holds the checks that
only your design provider has, and says at which step each section here applies.

## Component-resolution suitability

- **[Blocker]** a resolved component whose rendered affordances plainly **exceed** what the plan
  describes the node as being — a number field that renders increment/decrement steppers where the
  plan describes a plain numeric input, a combobox with a clear button, a select with a chevron the
  plan never mentions — with no note that the extra affordance is intended and no prop named that
  suppresses it. Ask for the affordance inventory, not a second opinion about the design.
- **[Blocker]** a resolution stated **only as a name match** — an empty or restated
  `why this component` cell (`"the design node is called Select"`, `"closest match"`). The cell
  exists so that silence is visible; a cell that repeats the node's name is silence with characters
  in it.
- **[Warning]** a component resolved to a repo primitive where the plan's own description names a
  behavior that primitive does not have (a searchable list resolved to a plain `Select`).

## Placement

- **[Warning]** a **placement decision that disagrees with the file list** — e.g. it states the
  node "renders as a sibling of the section" while the file list edits only the section component
  (which would nest it), with no parent/page-level mount. Stated hierarchy and planned structure
  must agree.

## Analog, wiring, files and ledger

### Analog suitability

- **[Warning]** the chosen analog screen is a weak structural match for what the spec needs (e.g.
  a read-only list page chosen as the analog for a multi-step validated form). Name a closer
  analog if one is evident.
- **[Blocker]** no analog named at all for a non-trivial screen — the implementer will improvise
  structure, which is the failure mirroring the analog is meant to prevent.

### State→code wiring (requires the spec)

- **[Blocker]** a state/transition the spec declares with **no** planned mechanism in the plan —
  on the lane, an `RS-n` row with no wiring; elsewhere, a spec'd affordance the plan never mounts:
  the spec has "navigate-away → exit dialog" but the plan has no navigation-guard, or the spec has
  "Save → in-flight → snackbar + navigate" but the plan wires no mutation/pending/invalidation. A
  spec'd affordance with no plan ships dead.
- **[Warning]** a secondary state (error/empty/disabled) enumerated in the spec but absent from
  the plan's wiring.

### File coverage

- **[Warning]** the file list omits an obvious required file given the screens — a new route with
  no route-registration entry, a new component with no co-located test.

### Decision Ledger (contract: the `interviewing-baseline` protocol, via `intake-toolkit` where installed)

- **[Blocker]** the plan's `## Decision Ledger` section is missing or malformed: no rows AND no
  explicit empty form (`No decisions to record. The code settles every choice.`, or the older
  `No material decisions — all choices codebase-derived.`); or a row's provenance is outside the
  closed enum below.
- **[Blocker]** a spec Open Question or grilled resolution visibly consumed by the plan carries no
  ledger row — cite the plan step.
- Exceptions: the explicit empty form always satisfies the section check; a plan file whose git
  authored date (or mtime, if untracked) predates the ledger convention's merge gets a
  **Warning** instead — never infer "predates the rule" from content alone.

<!-- LOCKSTEP-BEGIN provenance-enum-mirror -->
- the closed provenance enum is `user-answered | user-delegated | codebase-derived | deferred | ticket-sourced`; `assumed` is never legal.
<!-- LOCKSTEP-END provenance-enum-mirror -->

## Reviewer baseline deltas

`review-toolkit:reviewer-baseline` loads automatically via the `skills:` frontmatter (by name, not
path — no relative path resolves in both the repo and installed-cache layouts). Take its
**Grounding Verdicts**, **Confidence Scoring**, **Tool Discipline**, and per-finding evidence
discipline. Two deltas apply, because this agent grades an **artifact before implementation**, not
a diff before merge:

- **Severity.** The baseline's Critical/Warning/Pre-existing ladder answers "Blocks merge?" —
  nothing merges at this stage. The local Blocker/Warning/Note ladder governs, mapping into the
  emitted `severity` as **Blocker → `blocker`**, **Warning → `major`** (high-impact) or
  **`minor`**, **Note → `nit`**.
- **Output.** Write the prose review of your agent file's Final Verdict section, then end with the
  `REVIEW_RESULT` sentinel and one fenced JSON block (`verdict`, `findings[]`, `summary`) and
  nothing after it.

## Verdict rule

**Trinary verdict rule:**

| Verdict      | When                                        |
| ------------ | ------------------------------------------- |
| `block`      | At least one Blocker.                       |
| `fix-and-go` | Zero Blockers, one or more Warnings.        |
| `pass`       | Zero Blockers, zero Warnings (Notes/empty). |

Omit empty severity sections. If the input is not a translation plan, return `N/A` with one line explaining why.
