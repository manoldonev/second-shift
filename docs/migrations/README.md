# Config migrations

`.claude/second-shift.config.json` is the marketplace's public API; `configVersion` is its
version. The contract:

- A config-schema-**breaking** change ⇒ major release tag + `configVersion` bump + a migration doc
  here named `vN-to-vN+1.md` (exact field-by-field: what moved, what to write instead, a
  before/after example).
- A key with no reader leaves the schema at a major release with **no** `configVersion` bump.
  config-lint rejects it by name, and a `Dead-key removal` section in the current version's
  migration doc tells the consumer to delete it.
- `config-lint` fails older configs WITH the pointer to that doc (never a bare "invalid") —
  a consumer's upgrade PR reviews itself. Newer-than-understood configs point at
  `docs/releasing.md` (upgrade the marketplace pin).
- Additive, non-breaking schema changes do NOT bump configVersion (unknown-key strictness
  means consumers adopt them by choice at their pinned ref).

**Honest history:** v2.0.0 predates this contract and shipped breaking key removals
(`gates.figma`, `gates.apiTests`) on `configVersion: 1` — [`v1-to-v2.md`](v1-to-v2.md)
documents that migration retroactively, and config-lint special-cases both removed keys
with pointers to it. From the release that ships this contract on, the rule binds:
a config-schema-breaking change ⇒ major tag + configVersion bump + migration doc, before the
tag. Other breaking changes take a major tag without a `configVersion` bump; they are listed
below.

**One filename, two namespaces.** The marketplace version and `configVersion` are numbered
independently, and both crossed their 1 → 2 boundary — while the gate derives the migration
filename from `configVersion` alone. So [`v1-to-v2.md`](v1-to-v2.md) carries **both**
migrations under explicit part headings: part 1 the retroactive marketplace-v2.0.0 key
removals, part 2 the `configVersion` 1 → 2 retirement of the `planFilePattern` slice token.
Later `vN-to-vN+1.md` docs are configVersion-only; this collision is not expected to recur.

## Upgrade docs

- [`v1-to-v2.md`](v1-to-v2.md) — the v2.0.0 key removals, and the `planFilePattern` slice token.
- [`v2-to-v3.md`](v2-to-v3.md) — the scheduler replaces the gates: `topology`, `gates`,
  `stageParams`, `grillWaivers`, `design.liveRender.tolerancePx`/`cwd` leave the schema,
  `webComponentGlobs` moves under `reviewers`; its part 2 lists the files to delete from your repo
  (the merge-boundary CI job, the delta guard), the retired `LANE_*` knobs and how to
  get audit-toolkit back. Its dead-key removal sections cover `reviewers.default`,
  `paths.pipelineStateDir`, `tracker.bot`, `run` and `paths.runtimeData`.

## Breaking changes that are not config changes

These leave `configVersion` alone, so config-lint cannot point at them. Each is also in that
release's `CHANGELOG.md` entry. Upgrading across v13.0.0 or v14.0.0 straight to v3 config, follow
[`v2-to-v3.md`](v2-to-v3.md) part 2 instead of the steps below: it deletes the files they tell you
to re-copy or rename, and `/second-shift:doctor` flags a leftover copy of the CI workflow, its
check script or the delta guard.

- **v13.0.0** — the pipeline's scripts were renamed (`lean-gate.sh` → `milestone-gate.sh`,
  `lean-evidence.sh` → `boundary-evidence.sh`, `lean-reconcile.sh` → `reconcile.sh`,
  `orchestrate-lean.sh` → `orchestrate.sh`) and the `/dev-pipeline:*-lean` skill aliases were
  removed; use `/dev-pipeline:run`, `:build` and `:review`. If you carry the CI workflow,
  re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh` into
  `.claude/tools/` — an older copy fetches `lean-evidence.sh` and reds every PR once the pin moves.
- **v14.0.0** — the retired spellings stopped resolving, **silently**: export `LANE_*` instead
  of any `LEAN_*` knob, rename `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv`, and
  export `SECOND_SHIFT_BOUNDARY_EVIDENCE` instead of `SECOND_SHIFT_LEAN_EVIDENCE`. A leftover old
  spelling is ignored, so a run proceeds without the override rather than failing.
- **v16.0.0** — the `/dev-pipeline:pr-revision` skill was removed. Address PR review comments in
  your own session or with `/dev-pipeline:build`, and remove any reference to
  `/dev-pipeline:pr-revision`.
- **v17.0.0** — `/intake-toolkit:intake` became the only way into intake: the
  `/intake-toolkit:plan-interview <issue>`, `/intake-toolkit:intake-orchestrator`,
  `/intake-toolkit:intake-interviewer` and `/intake-toolkit:decomposition-reviewer` entries were
  removed, and the receipt lint refuses a Fan-out skip that does not name the operator. Enter a
  ticket with `/intake-toolkit:intake <issue>`; `plan-interview` remains for plan mode only. A
  receipt whose Fan-out section reads `skipped — by intake-orchestrator` or `by
  intake-interviewer` no longer lints: re-run `/intake-toolkit:intake <issue>`.
- **v18.0.0** — review-toolkit no longer ships the `review-lead-synth` agent, and review-lead
  no longer has synthesis-only mode. A caller that handed review-lead pre-dispatched findings
  invokes review-lead normally instead and lets it dispatch the reviewers.
- **v21.0.0** — three parts were removed:
  - The `review-toolkit:doc-updater` agent. Nothing replaces it. Only this agent read
    `.claude/second-shift/doc-routing.md`: delete the file or keep it, `/second-shift:doctor` accepts it.
  - The agents `design-toolkit:design-faithful` and `design-toolkit:design-faithful-spec`. Load the
    skill of the same name instead. It runs on the model and effort of the session that loads it.
  - The guessed branch prefix. A run used to borrow the prefix of most remote branches when no
    `tracker.branchPrefix` was set. It now stops with `env-branch-prefix`, also in a repo with no config
    file. Set `tracker.branchPrefix` in `.claude/second-shift.config.json`, or your own in
    `.claude/second-shift.config.local.json`. To keep your branch names, use the prefix that the runs
    borrowed. `/second-shift:doctor` and `config-lint` do not report a missing key. A
    `.claude/tools/second-shift-doctor.sh` that you copied from an older release still says that the
    prefix is derived from the remote, until you copy it again.
