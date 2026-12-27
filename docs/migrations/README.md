# Config migrations

`.claude/second-shift.config.json` is the marketplace's public API; `configVersion` is its
version. The contract:

- A config-schema-**breaking** change ⇒ major release tag + `configVersion` bump + a migration doc
  here named `vN-to-vN+1.md` (exact field-by-field: what moved, what to write instead, a
  before/after example).
- A key with no reader leaves the schema at a major release with **no** `configVersion` bump.
  config-lint rejects it as an unknown key, with its path and a pointer to the migration doc, where a
  `Dead-key removal` section tells the consumer to delete it.
- `config-lint` fails older configs WITH the pointer to that doc (never a bare "invalid") —
  a consumer's upgrade PR reviews itself. Newer-than-understood configs point at
  `docs/releasing.md` (upgrade the marketplace pin).
- Additive, non-breaking schema changes do NOT bump configVersion (unknown-key strictness
  means consumers adopt them by choice at their pinned ref).

**Honest history:** other breaking changes take a major tag without a `configVersion` bump; they
are listed below.

## Upgrade docs

- [`v2-to-v3.md`](v2-to-v3.md) — the scheduler replaces the gates: `topology`, `gates`,
  `stageParams`, `grillWaivers`, `design.liveRender.tolerancePx`/`cwd` leave the schema,
  `webComponentGlobs` moves under `reviewers`; its part 2 lists the files to delete from your repo
  (the merge-boundary CI job, the delta guard), the retired `LANE_*` knobs and how to
  get audit-toolkit back. Its dead-key removal sections cover `reviewers.default`,
  `paths.pipelineStateDir`, `tracker.bot`, `run` and `paths.runtimeData`.

## Breaking changes that are not config changes

These leave `configVersion` alone, so config-lint cannot point at them. Each is also in that
release's page in the [GitHub releases](https://github.com/manoldonev/second-shift/releases).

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
- **v21.0.0** — these parts were removed:
  - The model settings for `spec-reviewer` and `codebase-explorer`. `reviewers.modelOverrides` and
    `reviewers.tierMap` do not reach the agents that intake starts with `Task`: these two and
    `implementability-probe` run on the model in their agent file. A repo whose subscription lacks
    that model cannot retarget them.
  - The `review-toolkit:doc-updater` agent. Nothing replaces it. Only this agent read
    `.claude/second-shift/doc-routing.md`: delete the file or keep it.
  - The agents `design-toolkit:design-faithful` and `design-toolkit:design-faithful-spec`. Load the
    skill of the same name instead. It runs on the model and effort of the session that loads it.
  - The guessed branch prefix. A run used to borrow the prefix of most remote branches when no
    `tracker.branchPrefix` was set. It now stops with `env-branch-prefix`, also in a repo with no config
    file. Set `tracker.branchPrefix` in `.claude/second-shift.config.json`, or your own in
    `.claude/second-shift.config.local.json`. To keep your branch names, use the prefix that the runs
    borrowed. `/second-shift:doctor` and `config-lint` do not report a missing key. A
    `.claude/tools/second-shift-doctor.sh` that you copied from an older release still says that the
    prefix is derived from the remote, until a new `/second-shift:onboard` replaces its hook.
  - The hooks that ran at a commit. A failing type-check no longer denies a `git commit` in a session:
    add your own git hook if you want the type-check there. A `reviewers.add` entry without an agent
    file shows as a FAIL in `/second-shift:doctor`. Nothing reads `.claude/second-shift/.known-sections`
    any more: you can delete it. The list of hooks in your `.claude/SECOND-SHIFT.md` is out of date
    until you copy the file again.
  - The tool limit of `scope-completeness-reviewer`. It reads ticket text, and only your own permissions
    limit its MCP tools now. When you allow the write tools of a tracker's MCP server, that covers this
    agent too: deny them in your settings if you do not want that.
  - The saved screens of a Claude Design. Under `design.provider: "claude-design"`, a `frame` cell now
    always names a file committed in the repo. The `Design source:` line and the saved-file lines of an
    older receipt or record are ignored. A cell that names a saved screen stops the run with
    `env-design-unsaved`, unless the repo has a file at that path. When no run has started, commit the
    files and name them in the cells. When the record is already on the ticket's branch, its cells
    cannot change: commit each file on that branch at the path that the cell names, then `--resume`, or
    start over. "Export a design into the repo" of `/design-toolkit:design-faithful-spec` gets the files
    from the design. You can delete an old `.claude/pipeline-state/<issue>-design/` directory.
  - The two scripts that onboarding copied into a repo, and the check of extension file names. There is
    nothing to do: the copies keep working. After you run `/second-shift:onboard` again, you can delete
    `.claude/tools/second-shift-doctor.sh`, `.claude/tools/second-shift-unclaim.sh` (when you took the
    new unclaim workflow) and `.claude/second-shift/.known-extensions`.
  - The check that a new test fails without the change, and the check of the test tags in the task plan.
    The review now names the test of each criterion. Delete `testRunners` and `testSupport` from your
    config when you like: v21 ignores them, and v22.0.0 refuses them. The slug
    `plan-coverage-uncheckable` no longer occurs.
  - The servers that a run started, and the headless browser of its review with the saved login. v21
    ignores `design.liveRender.servers` and `design.liveRender.storageState`, and v22.0.0 refuses them:
    delete them. Start the services that the render needs yourself before a run, and set
    `design.liveRender.readyProbe`. The review compares each render with its frame by eye. For exact
    values, a person runs `/design-toolkit:frame-compare`. Update all second-shift plugins together. The
    slug `env-lsof` no longer occurs.
